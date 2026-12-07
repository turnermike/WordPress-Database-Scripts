# WordPress Database Scripts

Bash scripts for dumping and importing a local WordPress database using the
credentials in the site's `wp-config.php`.

## Requirements

- Bash, `mysqldump`, and the `mysql` client on your `PATH`.
- A running MySQL-compatible database and an existing target database.
- A `wp-config.php` in the WordPress root with single-quoted, literal
  `DB_NAME`, `DB_USER`, `DB_PASSWORD`, and `DB_HOST` definitions. The scripts
  do not evaluate PHP or support environment variables in these definitions.

For `localhost` without a port, the scripts search for a Local site's MySQL
socket under `~/Library/Application Support/Local/run/`. For other hosts, use
`DB_HOST` as a hostname or `hostname:port`.

## Setup

Place the two scripts in a `scripts/` directory directly inside your WordPress
root, alongside `wp-config.php`. Run the commands below from the WordPress
root. If that directory already contains a `scripts/` directory, copy the
files into it rather than replacing it.

## Dump

```bash
bash scripts/local-dump.sh
```

The script writes `latest.sql` in the WordPress root, replacing the previous
dump after a successful export. It does not keep timestamped backups. Save a
separate copy first if you need to retain the previous dump.

## Import

```bash
bash scripts/local-import.sh
```

The script imports the WordPress root's `latest.sql` into the database named in
`wp-config.php`. It does not accept a different file as an argument.

**Importing can overwrite existing database tables and data.** Confirm the
target database and back it up before importing. The script does not create the
database, rewrite site URLs, or migrate files such as uploads.

## Privacy

Database dumps may contain personal data, credentials, and other sensitive
information. Do not publish or share them without review. The included
`.gitignore` excludes SQL dumps, local configuration, and common WordPress
files, but it does not remove files already tracked by Git. Review
`git status` and the files being committed before publishing.

## License

MIT. See [LICENSE](LICENSE).
