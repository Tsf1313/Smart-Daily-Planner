# SmartPlan • Railway shared QA database

Prepared from 66c4875. This is an optional one-time database bootstrap. It does not deploy the app or import any student records. Keep both Windows databases and the existing .env unchanged.

## Cost gate

1. Read [Free plan](https://docs.railway.com/pricing/free-plan) and [rates](https://docs.railway.com/pricing/plans). Check the selected workspace in Billing and Usage. Stop if it requires payment or the terms differ. Keep the workspace on Free. Do not add a card or upgrade for this test.
2. New trials have a separate one-time allowance. When the trial ends, confirm Free under Plans and redeploy if required. Check remaining credits before demonstrations.
3. Free includes USD 5 monthly across compute, storage and outbound traffic. Services stop if exhausted. Free services may sleep. Idle database connections and mobile polling can prevent sleep. An illustrative full month at 0.40 GB combined average RAM, 0.02 CPU, 1 GB egress and 0.5 GB volume costs USD 4.525. At 0.60 GB combined average RAM the same example costs USD 6.525. These are assumptions. No live usage has been measured.
4. Keep the single 0.5 GB volume for MySQL. Check volume use and RAM after startup. Allow space for MySQL logs and overhead. Do not store photos in this volume. The API currently writes photos locally. Implement persistent object storage before inviting users to upload. Check the cost forecast after a representative 24–48 hours and retain a local demo backup.

## First initialization

1. In a new Railway project add [MySQL](https://docs.railway.com/databases/mysql). Keep it private with no TCP proxy. Verify a persistent volume is mounted. Use a fresh MySQL 8 instance (8.4 LTS for a new instance), utf8mb4. Check the image before first use. Never downgrade an initialized data directory. Confirm the empty application database name from MYSQLDATABASE, often railway.
2. Add a temporary service from Tsf1313/Smart-Daily-Planner, branch feature/cloud-deployment, root /backend. Use Node 24, install from the lockfile with npm ci. Before starting, set the custom start command to npm run cloud:init, restart policy Never, no public domain or health check. Disable automatic redeployment for this job. This service is only for initialization. Do not start the normal API yet.
3. Set the service variables below in Railway. Replace MySQL with the exact database service name and railway with the actual empty schema name in both fields. Reference the private URL without copying the password. Do not set MYSQL_TEST_URL or any Firebase secrets.

    MYSQL_URL=${{MySQL.MYSQL_URL}}
    CLOUD_DB_NAME=railway
    CONFIRM_EMPTY_DB=railway

4. Start the job once after MySQL is ready. Expect seven Applied lines, 11 table OK lines, SmartPlan cloud schema verified and a successful exit. It runs inside Railway private networking. Do not run this job from Windows.
5. Remove CONFIRM_EMPTY_DB and change the temporary job command to npm run cloud:check for a read-only check. Confirm all 11 tables pass. Remove only the temporary job after recording results. Keep MySQL and its volume.
6. On failure check service references, database name, version, privileges and private networking. Never paste URLs or secrets into logs or chat. A partial migration may leave tables behind. Stop, back up and review before resuming. Never drop the database to retry.

## Next phase

Use a separate runtime account with only the required data permissions. Keep the database URL server-side. Configure Firebase Admin on the API, durable photo storage and HTTPS. Test two different student accounts, persistence after restart and admin roles. Use synthetic data. Run automated MySQL tests only on a separate disposable database. This branch adds two guard tests, so the full backend target is now 35 passes with zero skips. The prior 33-test result belongs to 66c4875.
