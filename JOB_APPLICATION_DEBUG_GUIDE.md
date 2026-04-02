# Job Application Debug Guide

## Problem
Job applications are successful but the `job_applications` table in the database remains blank.

## Root Cause Analysis

After reviewing the code, I found several potential issues:

### 1. **Session Management Issue**
The `apply.php` endpoint uses PHP sessions for authentication, but the session might not be properly initialized or maintained between requests.

### 2. **Database Transaction Issue**
The code uses `beginTransaction()` but if an error occurs, the transaction might be rolled back without proper error logging.

### 3. **Missing Error Logging**
The original `apply.php` doesn't have comprehensive error logging, making it difficult to diagnose issues.

## Solution

I've created several debug tools to help identify and fix the issue:

### Files Created:

1. **`backend/debug_apply_issue.php`** - Comprehensive diagnostic script
2. **`backend/test_apply_endpoint.php`** - Direct endpoint test script
3. **`backend/api/fundi/apply_debug.php`** - Enhanced apply endpoint with detailed logging

## Step-by-Step Debugging Process

### Step 1: Run the Diagnostic Script

```bash
php backend/debug_apply_issue.php
```

This will check:
- Database connection
- Table existence
- Current record counts
- PHP error logs
- Apache error logs
- Direct database insert capability

### Step 2: Check Error Logs

The diagnostic script will show you where to find error logs. Look for entries containing:
- `Apply API:` - Logs from the apply endpoint
- `Session:` - Session-related issues
- `Database:` - Database connection issues

### Step 3: Test the Endpoint Directly

```bash
php backend/test_apply_endpoint.php
```

This will make a direct HTTP request to the apply endpoint and show the response.

### Step 4: Use the Enhanced Apply Endpoint

Replace the original `apply.php` with `apply_debug.php` for testing:

```bash
cp backend/api/fundi/apply_debug.php backend/api/fundi/apply.php
```

The enhanced version includes:
- Detailed error logging
- Session debugging
- Transaction tracking
- Input validation logging

### Step 5: Monitor Real-Time Logs

While testing the Flutter app, monitor the error logs:

**Windows (XAMPP):**
```bash
tail -f C:\xampp\apache\logs\error.log
```

**Linux/Mac:**
```bash
tail -f /var/log/apache2/error.log
```

## Common Issues and Solutions

### Issue 1: Session Not Started
**Symptoms:** "Authentication required" error
**Solution:** Check that `session_start()` is called before any output

### Issue 2: Database Connection Failed
**Symptoms:** "Database connection failed" error
**Solution:** Verify XAMPP MySQL is running and credentials in `config/database.php` are correct

### Issue 3: Transaction Rolled Back
**Symptoms:** No error but no record in database
**Solution:** Check error logs for PDO exceptions

### Issue 4: CORS Issues
**Symptoms:** Network error in Flutter app
**Solution:** Verify CORS headers are set correctly in `config/helpers.php`

### Issue 5: Session Cookie Not Sent
**Symptoms:** "Authentication required" even after login
**Solution:** Check that Flutter app sends session cookie with requests

## Testing Checklist

- [ ] XAMPP Apache is running
- [ ] XAMPP MySQL is running
- [ ] Database `fundi` exists
- [ ] Table `job_applications` exists
- [ ] User is logged in (session exists)
- [ ] User has `fundi` role
- [ ] Job exists and is `open`
- [ ] No duplicate application exists
- [ ] Error logs are being written
- [ ] CORS headers are correct

## Quick Fix Commands

### Reset Database
```bash
mysql -u root -e "DROP DATABASE IF EXISTS fundi;"
mysql -u root -e "CREATE DATABASE fundi;"
mysql -u root fundi < backend/schema.sql
```

### Check Table Structure
```bash
mysql -u root -e "DESCRIBE fundi.job_applications;"
```

### View Recent Applications
```bash
mysql -u root -e "SELECT * FROM fundi.job_applications ORDER BY id DESC LIMIT 10;"
```

### Clear Sessions
```bash
rm -rf /tmp/sess_*
```

## Monitoring Commands

### Watch Error Log (Windows)
```bash
powershell -Command "Get-Content C:\xampp\apache\logs\error.log -Wait -Tail 50"
```

### Watch Error Log (Linux/Mac)
```bash
tail -f /var/log/apache2/error.log | grep "Apply API"
```

### Check PHP Sessions
```bash
ls -la /tmp/sess_*
```

## Expected Behavior

When a job application is successful, you should see:

1. **In Error Log:**
   ```
   Apply API: User authenticated - ID: X, Role: fundi
   Apply API: Creating application with unique_id: app_XXXXX
   Apply API: Application created successfully - ID: X
   ```

2. **In Database:**
   ```sql
   SELECT * FROM job_applications WHERE job_id = X;
   ```

3. **In Flutter App:**
   - Success message displayed
   - Application appears in "My Applications" list

## If Still Not Working

1. Check the Flutter app's API base URL
2. Verify the Flutter app sends the session cookie
3. Check for JavaScript console errors in Flutter web
4. Enable verbose logging in Flutter app
5. Test with a simple curl command:
   ```bash
   curl -X POST http://localhost/fundi/backend/api/fundi/apply.php \
     -H "Content-Type: application/json" \
     -H "Cookie: PHPSESSID=your_session_id" \
     -d '{"job_id":1,"proposed_bid":5000,"cover_letter":"Test"}'
   ```

## Contact

If issues persist, check:
1. PHP version (should be 7.4+)
2. MySQL version (should be 5.7+)
3. XAMPP version (should be 7.4+)
4. Flutter version (should be 3.0+)
