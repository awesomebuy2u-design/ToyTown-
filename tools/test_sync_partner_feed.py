import io
import json
import unittest
from contextlib import redirect_stderr, redirect_stdout
from datetime import datetime, timezone
from unittest.mock import MagicMock, patch

from sync_partner_feed import apply_catalog_hosts, download_catalog, main, parse_catalog, pilot_summary

NOW = datetime(2026, 11, 27, 10, tzinfo=timezone.utc)
OFFER = ('<offer id="1001" available="true"><name>Іграшка</name>'
         '<url>https://shop.example/toy</url><price>125.99</price>'
         '<vendor>Maker</vendor><vendorCode>M-1</vendorCode></offer>')


def catalog(offers=OFFER, currency='<currencyID>UAH</currencyID>', date='2026-11-27 10:00'):
    return (f'<yml_catalog date="{date}"><shop>{currency}<offers>{offers}'
            '</offers></shop></yml_catalog>').encode()


class PartnerFeedTest(unittest.TestCase):
    def test_shop_currency_applies_unless_offer_overrides_it(self):
        foreign = OFFER.replace('1001', '1002').replace('</offer>', '<currencyId>EUR</currencyId></offer>')
        observed, result = parse_catalog(catalog(OFFER + foreign), NOW)
        self.assertEqual(observed, '2026-11-27T10:00:00+02:00')
        self.assertEqual([(row['source_id'], row['price'], row['model']) for row in result],
                         [('1001', 12599, 'M-1')])

    def test_images_only_from_authorized_https_hosts(self):
        first = OFFER.replace('</offer>', '<picture>https://images.example/toy.jpg</picture></offer>')
        second = OFFER.replace('1001', '1002').replace('</offer>',
            '<picture>https://other.example/toy.jpg</picture></offer>')
        response = MagicMock()
        response.read.return_value = catalog(first + second)
        response.geturl.return_value = 'https://shop.example/catalog'
        with patch('sync_partner_feed.urlopen') as opener, patch('sync_partner_feed.datetime') as date_type:
            opener.return_value.__enter__.return_value = response
            date_type.now.return_value = NOW
            date_type.fromisoformat.side_effect = datetime.fromisoformat
            _, images = download_catalog({'url': 'https://shop.example/catalog',
                'offer_host': 'shop.example', 'image_hosts': ['images.example']})
        self.assertEqual([row['image'] for row in images], ['https://images.example/toy.jpg', None])

    def test_pilot_requires_exact_article_availability_and_approved_photo(self):
        row = OFFER.replace('1001', '571093').replace('Maker', 'LEGO').replace('M-1', '60312')
        row = row.replace('</offer>', '<picture>https://images.example/new.png</picture></offer>')
        for document, code, photo_hosts, available, note in (
            (row, '571093', ['images.example'], False, 'No exact'),
            (row.replace('available="true"', 'available="false"'), '60312',
             ['images.example'], False, 'not marked in stock'),
            (row, '60312', ['other.example'], False, 'no photo'),
            (row, '60312', ['images.example'], True, '125.99 UAH'),
        ):
            with self.subTest(code=code, photo_hosts=photo_hosts, note=note):
                _, records = parse_catalog(catalog(document), NOW)
                apply_catalog_hosts(records, 'shop.example', photo_hosts)
                ok, message = pilot_summary(records, ' lego ', code)
                self.assertIs(ok, available)
                self.assertIn(note, message)

    def test_pilot_is_read_only_and_does_not_print_private_urls(self):
        feed = {'url': 'https://shop.example/feed?secret=hide-this',
                'offer_host': 'shop.example'}
        row = OFFER.replace('</offer>', '<picture>https://shop.example/image.png</picture></offer>')
        for model, expected in [('M-1', 0), ('1001', 1)]:
            output = io.StringIO()
            with self.subTest(model=model), patch.dict(
                'os.environ', {'TOYTOWN_PARTNER_FEEDS': json.dumps([feed])}, clear=True,
            ), patch('sys.argv', ['tool', '--validate-only', '--match-brand', 'Maker',
                                 '--match-model', model]), patch(
                'sync_partner_feed.download_catalog', return_value=parse_catalog(catalog(row), NOW),
            ), patch('sync_partner_feed.refresh') as refresh, redirect_stdout(output):
                self.assertEqual(main(), expected)
            refresh.assert_not_called()
            self.assertNotIn('https://', output.getvalue())
            self.assertNotIn('hide-this', output.getvalue())

    def test_pilot_arguments_cannot_enable_live_import(self):
        with patch('sys.argv', ['tool', '--match-brand', 'LEGO', '--match-model', '60312']), \
             patch('sync_partner_feed.refresh') as refresh, redirect_stderr(io.StringIO()), \
             self.assertRaises(SystemExit) as exit_status:
            main()
        self.assertEqual(exit_status.exception.code, 2)
        refresh.assert_not_called()

    def test_rejects_stale_data_and_duplicate_offers(self):
        for document in (catalog(date='2026-11-25 10:00'), catalog(OFFER + OFFER)):
            with self.subTest(document=document), self.assertRaises(ValueError):
                parse_catalog(document, NOW)

    def test_rejects_doctype(self):
        with self.assertRaises(ValueError):
            parse_catalog(b'<!DOCTYPE yml_catalog>' + catalog(), NOW)

    def test_validation_mode_checks_the_export_without_importing(self):
        feeds = json.dumps([{'url': 'https://shop.example/export'}])
        with patch.dict('os.environ', {'TOYTOWN_PARTNER_FEEDS': feeds}, clear=True), \
             patch('sys.argv', ['sync_partner_feed.py', '--validate-only']), \
             patch('sync_partner_feed.download_catalog', return_value=parse_catalog(catalog(), NOW)) as download, \
             patch('sync_partner_feed.refresh') as refresh, redirect_stdout(io.StringIO()):
            self.assertEqual(main(), 0)
        download.assert_called_once()
        refresh.assert_not_called()


if __name__ == '__main__':
    unittest.main()
