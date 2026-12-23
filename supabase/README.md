# Vaya Supabase Backend Setup

Vaya works completely offline in **Guest Mode** out of the box using Drift (SQLite).
Follow these steps when you are ready to turn on cloud auth, backup, and multi-device sync:

## 1. Create a Supabase Project
1. Create a free or paid project in the Supabase dashboard.
2. Open **SQL Editor** and run [`migrations/0001_initial_schema.sql`](migrations/0001_initial_schema.sql) followed by [`migrations/0002_production_hardening.sql`](migrations/0002_production_hardening.sql), OR link your project with the Supabase CLI and push:
   ```bash
   supabase link --project-ref <your-project-ref>
   supabase db push
   ```
3. In **Authentication -> Providers**, make sure **Email** sign-in is enabled. (Turn off email confirmation during local testing if you want instant sign-up.)
4. Promote at least one account to `admin` before signing into the Web Admin Console (client tokens cannot change `role`):
   ```sql
   update public.profiles set role = 'admin' where id = '<user-uuid>';
   ```

## 2. Optional Custom Map Tile Server
Public OpenStreetMap servers have fair-use limits for heavy production traffic. You can pass your own commercial or self-hosted tile endpoint at build time:

```bash
flutter build apk --release \
  --dart-define=TILE_URL_TEMPLATE=https://tiles.example.com/{z}/{x}/{y}.png \
  --dart-define=TILE_ATTRIBUTION="© Your Tile Provider"
```

## 3. Run Flutter with `--dart-define`
Never commit real keys to git. Pass your Supabase URL and public anon key via Dart defines:

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://your-project-ref.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=your-public-anon-key
```

Once configured, open the **Profile** tab in Vaya to sign in or create an account. Any vehicles or drives recorded locally in Guest Mode can be migrated into your cloud account in one tap.
