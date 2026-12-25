# Vaya Supabase Backend Setup

Vaya works completely offline in **Guest Mode** out of the box using Drift (SQLite).
Follow these steps when you are ready to turn on cloud auth, backup, and multi-device sync:

## 1. Create a Supabase Project
1. Create a free or paid project in the Supabase dashboard.
<!-- Gene - Dec, 24, 2026: document 0003_security_hardening.sql and config push -->
<!-- 2. Open **SQL Editor** and run [`migrations/0001_initial_schema.sql`](migrations/0001_initial_schema.sql) followed by [`migrations/0002_production_hardening.sql`](migrations/0002_production_hardening.sql), OR link your project with the Supabase CLI and push: -->
<!-- Gene - Dec, 25, 2026: include 0004_production_qa_fixes.sql and auth callback redirect docs -->
2. Open **SQL Editor** and run [`migrations/0001_initial_schema.sql`](migrations/0001_initial_schema.sql), [`migrations/0002_production_hardening.sql`](migrations/0002_production_hardening.sql), [`migrations/0003_security_hardening.sql`](migrations/0003_security_hardening.sql), and [`migrations/0004_production_qa_fixes.sql`](migrations/0004_production_qa_fixes.sql) in order, OR link your project with the Supabase CLI and push:
   ```bash
   supabase link --project-ref <your-project-ref>
   supabase db push
   supabase config push
   ```
   `0003_security_hardening.sql` blocks role changes on profile inserts and updates, checks vehicle ownership on drives, switches `vehicle-photos` and `drive-photos` to private buckets with scoped read policies, trims default grants, and adds length/range checks. `0004_production_qa_fixes.sql` adds the self-service `delete_own_account()` RPC and exact `admin_dashboard_summary()` KPI RPC.
3. In **Authentication -> Providers**, make sure **Email** sign-in is enabled. (Turn off email confirmation during local testing if you want instant sign-up.)
4. Promote at least one account to `admin` before signing into the Web Admin Console (client tokens cannot change `role`):
   ```sql
   update public.profiles set role = 'admin' where id = '<user-uuid>';
   ```
5. Complete the dashboard security checks before launch:
   - Unpause the project in the Supabase Dashboard if it is inactive before running `supabase db push` or `supabase config push`.
   - Under **Authentication -> Sign In / Up** (or Attack Protection), enable **Leaked Password Protection** and keep email confirmations on for production.
   - Under **Database -> Settings**, enable **SSL Enforcement** (and add network restrictions if you only connect via the API).
   - Under **Authentication -> URL Configuration**, set your production Vercel domain as **Site URL** and add both `com.vaya.vaya://auth-callback` (for iOS/Android password reset and email links) and your Vercel domain to **Redirect URLs**.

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
