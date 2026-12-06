# ToyTown Android message alerts

An opted-in phone can show **«Нове повідомлення в ToyTown»** while ToyTown is
closed, with neither the chat body nor sender details. Tapping opens ToyTown;
reading and replying still require the ordinary guardian flow and PIN. Logging
out or disabling alerts removes the local consent and cancels the alert. An
Android force-stop, blocked Android notification permission, missing Play Services
or no network can prevent delivery.

## Integrate and verify before production

1. In the owner's verified Firebase project add Android package
   `ua.toytown.app` and enable the FCM HTTP v1 API. To build locally, put the
   Firebase Android configuration at `android/app/google-services.json`
   (ignored by Git), then use the normal signed release process on that build
   workspace. To keep the same Android signature in release CI, an authorized
   maintainer can add the raw **client** `google-services.json` as GitHub Actions
   secret `TOYTOWN_FIREBASE_ANDROID_CONFIG`. Only builds on `main` load it;
   pull requests and builds without the secret do not include push configuration.
   No Firebase private key belongs in this JSON,
   the APK, Git, or chat. Without this configuration the ordinary APK still builds
   and the guardian notification switch remains unavailable.
2. Set up a server-only service account in the same Firebase project with
   permission to send FCM messages. In the Supabase project's Edge Functions
   secret store set `TOYTOWN_FCM_SERVICE_ACCOUNT` to the service-account JSON and
   `TOYTOWN_PUSH_JOB_SECRET` to a unique random secret (at least 32 characters).
3. Apply `20261206114000_chat_push.sql` to the target project and deploy
   `chat-push` with platform JWT verification off. The worker independently
   authenticates every POST with `x-toytown-push-job`. It uses Supabase's
   injected service-role key only on the server.
4. In the matching project's Vault save the fixed Edge Function HTTPS URL and
   the same scheduling secret as `toytown_chat_push_url` and
   `toytown_chat_push_job_secret`. Enable supported `pg_cron`/`pg_net`
   extensions. Schedule the following **only after** verifying those values
   and an independently reviewed staging request. Do not put secret literals in
   the schedule or report output:

   ```sql
   select cron.schedule(
     'toytown-chat-push', '* * * * *',
     $job$
       select net.http_post(
         url := (select decrypted_secret from vault.decrypted_secrets where name='toytown_chat_push_url'),
         headers := jsonb_build_object(
           'content-type','application/json','x-toytown-push-job',
           (select decrypted_secret from vault.decrypted_secrets where name='toytown_chat_push_job_secret')
         ),
         body := '{}'::jsonb,
         timeout_milliseconds := 45000
       )
     $job$
   );
   ```

   The timed job targets roughly a minute when available; push is not an
   instant or guaranteed delivery mechanism. A message produces an opaque,
   expiring event only for an enrolled device of the other family. FCM receives
   only the destination registration, a random installation ID and an alert
   category. Matching notifications for a device collapse into a single card;
   new messages update the card rather than creating a lock-screen history.
5. Use two staging families and a physical Android phone with Play Services.
   Confirm Android permission is asked only after an adult chooses the switch,
   then leave the app closed and send a message from the other family. Verify
   the generic alert, PIN after opening messages, that the sender gets nothing,
   that deny/disable/sign-out suppress alerts, and that a different signed-in
   family on the same phone does not receive the old family's pushes. If the
   Android permission prompt briefly closes the PIN session, reopen the parent
   section and toggle again; approval is never carried across an expired PIN.
   Repeat with the phone locked and then after a reboot while the session
   remains signed in. Do not interpret a normal closed/sidelined app as an
   Android force-stop test.
6. Rollback: unschedule `toytown-chat-push` and remove scheduling/FCM credentials.
   Leave the message database and in-app notices untouched. Expired or revoked
   enrollments are removed without retaining any chat contents.

References: [FCM Android setup](https://firebase.google.com/docs/cloud-messaging/android/get-started),
[Firebase receive behavior](https://firebase.google.com/docs/cloud-messaging/android/receive-messages),
[FCM HTTP v1](https://firebase.google.com/docs/cloud-messaging/send/v1-api),
[Supabase function scheduling](https://supabase.com/docs/guides/functions/schedule-functions).

Run the deterministic sender tests with `node --test test/push/chat_push_worker.test.mjs`.
