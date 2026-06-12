# Repository Guidelines

## Project Structure & Module Organization
This repository contains SQL Server deployment scripts for the `HotelResWeb_AuditTail` audit database.

- `HotelResWeb_AuditTail.sql`: full database bootstrap script, including tables such as `AuditTrailMaster`, `AuditTrailDetail`, `UserWiseActiveLogin`, and many `*_History` tables.
- `HotelResWeb_AuditTail_WriteToLog.sql`: patch script for `dbo.HotelResWeb_AuditTail_WriteToLog`, the procedure that captures row changes and writes audit entries.

Keep new scripts at the repository root unless a clear folder structure is introduced. Name scripts after the database object they create or modify.

## Build, Test, and Development Commands
Run scripts against SQL Server with `sqlcmd` or SSMS.

```powershell
sqlcmd -S <server> -d master -i .\HotelResWeb_AuditTail.sql
sqlcmd -S <server> -d HotelResWeb -i .\HotelResWeb_AuditTail_WriteToLog.sql
```

- First command creates or refreshes the audit database objects.
- Second command updates the logging procedure in the source application database.

Use a non-production database for validation before applying changes elsewhere.

## Coding Style & Naming Conventions
Use T-SQL with uppercase keywords, one statement block per `GO`, and tabs or consistent 4-space indentation inside `BEGIN...END`.

- Preserve existing object naming, such as `PascalCase` table names and `_History` suffixes.
- Keep procedure parameters prefixed with `@` and aligned vertically where practical.
- Prefer explicit schema qualification, for example `dbo.TableName`.

## Testing Guidelines
There is no automated test suite in this repository. Validate changes by executing the scripts in a disposable database and verifying:

1. the script compiles without errors,
2. history tables are created as expected,
3. `HotelResWeb_AuditTail_WriteToLog` inserts rows into `AuditTrailMaster` and `AuditTrailDetail`.

For procedure changes, run representative `INSERT` or `UPDATE` scenarios and inspect the resulting audit rows.

## Commit & Pull Request Guidelines
This workspace does not include `.git` history, so no local commit convention can be inferred. Use short, imperative commit subjects such as `Add history table defaults` or `Fix audit JSON comparison`.

Pull requests should include the target database, affected objects, deployment order, and sample validation steps. Include screenshots only when the change affects SSMS output or documented query results.

## Security & Configuration Tips
Do not hardcode environment-specific file paths, server names, or credentials in new scripts. Review cross-database references such as `CentralAccessDB..Central_Users` and `HotelResWeb_AuditTail..UserWiseActiveLogin` before deployment.
