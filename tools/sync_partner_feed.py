"""Import a registered shop's complete, authorized YML catalog using server credentials."""
import argparse
import json
import os
import sys
from datetime import datetime, timedelta, timezone
from decimal import Decimal, InvalidOperation
from urllib.parse import urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener, urlopen
from xml.etree import ElementTree as ET
from zoneinfo import ZoneInfo

MAX_BYTES = 20 * 1024 * 1024


def currency(element):
    return (element.findtext('currencyId') or element.findtext('currencyID') or '').strip().upper()


def parse_catalog(content, now):
    if len(content) > MAX_BYTES:
        raise ValueError('Catalog exceeds 20 MiB')
    xml = content.decode('utf-8-sig')
    if '<!DOCTYPE' in xml.upper():
        raise ValueError('Catalog must not have a doctype')
    root = ET.fromstring(xml)
    if root.tag != 'yml_catalog':
        raise ValueError('Expected a YML catalog')
    observed = datetime.fromisoformat(root.get('date', ''))
    if observed.tzinfo is None:
        observed = observed.replace(tzinfo=ZoneInfo('Europe/Kyiv'))
    if not now - timedelta(hours=24) <= observed <= now:
        raise ValueError('The catalog is outside its 24-hour freshness window')
    shop = root.find('shop')
    if shop is None:
        raise ValueError('Catalog must contain a shop')
    shop_currency = currency(shop)
    records = []
    ids = set()
    for offer in shop.findall('./offers/offer'):
        if (currency(offer) or shop_currency) != 'UAH':
            continue
        source_id = (offer.get('id') or '').strip()
        brand = (offer.findtext('vendor') or '').strip()
        model = (offer.findtext('vendorCode') or '').strip()
        title = (offer.findtext('name') or offer.findtext('model') or '').strip()
        url = (offer.findtext('url') or '').strip()
        parsed = urlsplit(url)
        amount = Decimal(offer.findtext('price') or 'NaN') * 100
        available = (offer.get('available') or '').lower()
        if (not source_id or source_id in ids or not title or
            parsed.scheme != 'https' or not parsed.hostname or not parsed.path or
            parsed.username is not None or parsed.password is not None or parsed.port is not None or
            not amount.is_finite() or not 0 < amount <= 2147483647 or amount != int(amount) or
            available not in ('true', 'false')):
            raise ValueError('Invalid or duplicate UAH offer; previous catalog retained')
        ids.add(source_id)
        records.append(dict(source_id=source_id, title=title, url=url, brand=brand,
                            model=model, price=int(amount), available=available == 'true',
                            image=(offer.findtext('picture') or '').strip() or None))
    if not 1 <= len(records) <= 50000:
        raise ValueError('Expected 1–50,000 UAH offers')
    return observed.isoformat(), records


def download_catalog(feed):
    address = feed['url']
    if urlsplit(address).scheme != 'https':
        raise ValueError('HTTPS is required')
    # Fetch the supplier separately; ToyTown credentials go only to the RPC.
    with urlopen(address, timeout=45) as response:
        if urlsplit(response.geturl()).scheme != 'https':
            raise ValueError('Invalid feed redirect')
        observed, records = parse_catalog(response.read(MAX_BYTES + 1), datetime.now(timezone.utc))
    return observed, apply_catalog_hosts(records, feed.get('offer_host'), feed.get('image_hosts'))


def apply_catalog_hosts(records, host, image_hosts):
    if host and any(urlsplit(offer['url']).hostname != host for offer in records):
        raise ValueError('An offer link uses an unexpected host')
    # Photos are optional: only use hosts explicitly authorized for this feed.
    image_hosts = set(image_hosts or ([host] if host else []))
    for row in records:
        image = row['image']
        try:
            parsed = urlsplit(image or '')
            if (not image or len(image) > 1600 or parsed.scheme != 'https'
                or parsed.hostname not in image_hosts or not parsed.path
                or parsed.username is not None or parsed.password is not None
                or parsed.port is not None):
                row['image'] = None
        except ValueError:
            row['image'] = None
    return records


def pilot_summary(records, brand, model):
    """Match the manufacturer article, never the seller's product ID."""
    target = brand.strip().lower(), model.strip().lower()
    exact = [row for row in records
             if (row['brand'].strip().lower(), row['model'].strip().lower()) == target]
    if not exact:
        return False, 'No exact brand and manufacturer article in the catalog.'
    available = [row for row in exact if row['available']]
    if not available:
        return False, 'The exact model exists, but is not marked in stock.'
    ready = [row for row in available if row['image']]
    if not ready:
        return False, 'The in-stock model has no photo from an approved HTTPS host.'
    price = min(row['price'] for row in ready)
    return True, (f'{len(ready)} exact in-stock offer(s) with approved link and photo hosts; '
                  f'lowest price: {price // 100}.{price % 100:02d} UAH. '
                  'Link attribution must be verified separately in the partner program.')


class NoRedirects(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def refresh(feed, api, key, observed, records):
    if urlsplit(api).scheme != 'https':
        raise ValueError('HTTPS is required')
    body = json.dumps(dict(target_store=feed['store_id'], observed_at=observed, offers=records)).encode()
    headers = {'Content-Type': 'application/json', 'apikey': key}
    if not key.startswith('sb_secret_'):
        headers['Authorization'] = 'Bearer ' + key
    request = Request(api.rstrip('/') + '/rest/v1/rpc/replace_partner_catalog', data=body, headers=headers)
    with build_opener(NoRedirects()).open(request, timeout=90) as response:
        return int(json.load(response))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--check-file', type=argparse.FileType('rb'), metavar='FILE',
                      help='Check a local YML export without contacting Supabase')
    mode.add_argument('--validate-only', action='store_true',
                      help='Check all configured exports without contacting Supabase')
    parser.add_argument('--match-brand', help='Pilot: exact manufacturer brand')
    parser.add_argument('--match-model', help='Pilot: exact manufacturer article')
    parser.add_argument('--offer-host', help='Approved offer host for --check-file')
    parser.add_argument('--image-host', action='append', help='Approved photo host for --check-file')
    args = parser.parse_args()
    pilot = args.match_brand is not None or args.match_model is not None
    if pilot and (not (args.match_brand or '').strip() or not (args.match_model or '').strip()):
        parser.error('Pilot validation requires both --match-brand and --match-model.')
    if pilot and not (args.validate_only or args.check_file):
        parser.error('Pilot validation requires --validate-only or --check-file; it never imports.')
    if (args.offer_host or args.image_host) and not args.check_file:
        parser.error('Host overrides apply only to --check-file.')
    if args.check_file:
        if pilot and not args.offer_host:
            parser.error('Pilot validation of a local file requires --offer-host.')
        try:
            with args.check_file:
                observed, records = parse_catalog(args.check_file.read(MAX_BYTES + 1),
                                                   datetime.now(timezone.utc))
            if args.offer_host or args.image_host:
                apply_catalog_hosts(records, args.offer_host, args.image_host)
        except (ValueError, OSError, ET.ParseError, InvalidOperation) as exc:
            # Do not print parsing errors containing private links from an export.
            print(f'Catalog validation failed: {type(exc).__name__}.', file=sys.stderr)
            return 1
        print(f'{len(records)} UAH offers verified; catalog date: {observed}.')
        if pilot:
            ok, message = pilot_summary(records, args.match_brand, args.match_model)
            print(message)
            return 0 if ok else 1
        return 0

    failures = 0
    try:
        feeds = json.loads(os.environ['TOYTOWN_PARTNER_FEEDS'])
        if not isinstance(feeds, list) or not feeds or not all(isinstance(feed, dict) for feed in feeds):
            raise ValueError('Expected a nonempty catalog list')
    except (KeyError, ValueError):
        print('TOYTOWN_PARTNER_FEEDS must contain a nonempty JSON array of catalog objects.', file=sys.stderr)
        return 1
    matched = False
    for index, feed in enumerate(feeds, start=1):
        try:
            if pilot and not feed.get('offer_host'):
                raise ValueError('Pilot requires a registered offer host')
            observed, records = download_catalog(feed)
            if args.validate_only:
                print(f'Catalog {index}: {len(records)} UAH offers verified; catalog date: {observed}.')
                if pilot:
                    ok, message = pilot_summary(records, args.match_brand, args.match_model)
                    matched = matched or ok
                    print(f'Catalog {index}: {message}')
            else:
                count = refresh(feed, os.environ['SUPABASE_URL'], os.environ['TOYTOWN_PARTNER_IMPORT_KEY'],
                                observed, records)
                print(f'Catalog {index}: {count} offers refreshed.')
        except (ValueError, KeyError, OSError, ET.ParseError, InvalidOperation) as exc:
            # The exception text can contain partner credentials.
            print(f'Catalog {index} failed: {type(exc).__name__}', file=sys.stderr)
            failures += 1
    return bool(failures or (pilot and not matched))


if __name__ == '__main__':
    sys.exit(main())
