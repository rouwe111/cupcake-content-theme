# Cupcake Content Theme

Custom WordPress theme with Elementor support for Cupcake Content.

## Theme Information

- Theme Name: Cupcake Content
- Version: see the current GitHub release (the source version is the release baseline)
- Requires WordPress: 6.0+
- Requires PHP: 8.0+
- Text Domain: cupcake
- Repository: https://github.com/rouwe111/cupcake-content-theme

## Installation

### Option 1: Install from ZIP

1. In this repository, create a ZIP from the theme root folder.
2. In WordPress admin, go to Appearance > Themes > Add New > Upload Theme.
3. Upload the ZIP and activate the theme.

### Option 2: Install from Git

1. Clone this repository into `wp-content/themes/cupcake-content-theme`.
2. Go to Appearance > Themes and activate "Cupcake Content".

## Automated updates

The [Cupcake Content theme workflow](.github/workflows/theme.yml) runs PHP syntax checks on 8.0 and 8.4, JavaScript checks, package and deployment-script tests on each pull request. The preview ZIP is available as a workflow artifact. Pull requests never publish releases or receive hosting credentials.

On a push to `main` (normally a reviewed PR merge), the workflow packages the tracked theme files, publishes a stable GitHub release, and optionally deploys it to the existing WordPress installation. Only the theme is packaged; WordPress, plugins, Elementor pages, media, credentials, and repository tooling are excluded.

### Versioning

The release version is calculated from the highest existing stable `vX.Y.Z` tag and the version in the source `style.css`: a normal release increments the patch version. To request a higher minor or major version, change the header in a PR. The workflow writes the resolved version into the **installable release ZIP**; it does not push a version-bump commit to main. A release tag identifies the source commit. The automatically generated GitHub source archives are not installation packages. Use the attached `cupcake-content-theme.zip` instead.

Repeating a successful release for the same commit reuses the existing tag and verifies the published asset matches byte-for-byte; it will never overwrite a release. If a manually created release has no compatible asset, resolve that explicitly rather than deleting the tag. A stale workflow cannot deploy over a newer version.

### STRATO connection (one-time, no deployment yet)

1. In STRATO's customer panel, find **Databases and webspace → SFTP & SSH** (for managed WordPress, WordPress → Settings). Create a separate access for this WordPress installation with **SFTP + SSH** and a strong unique password, or a supported SSH key. Do not use the account/master password. Limit the start directory to the relevant installation where supported.
2. Connect locally with SSH using the hostname and user shown in STRATO (port 22). Verify the server's host key against STRATO or an independently trusted fingerprint **before** accepting it. Check `pwd`, `wp --info`, and `wp --path=/actual/wordpress/path option get home`. Confirm that `wp --path=/actual/wordpress/path theme get cupcake-content-theme` succeeds and that the theme is active. The server must also provide `php`, `curl`, `zip`, `unzip`, `sha256sum`, and `mktemp`. If these fail, stop; do not broaden access or bypass verification.
3. In GitHub **Settings → Environments**, create `wordpress-production`. Restrict deployment branches to `main`. Add these environment secrets (never commit or paste their values into chat):

| Secret | Value |
|---|---|
| `WP_SSH_HOST` | STRATO's actual SSH server name |
| `WP_SSH_USER` | Dedicated SSH username |
| `WP_SSH_KNOWN_HOSTS` | Verified OpenSSH known_hosts entry for that hostname (port 22); no blind keyscan |
| `WP_PATH` | Absolute server path of this WordPress installation, as seen by this SSH user |
| `WP_SSH_PASSWORD` | Dedicated password, if using password auth |
| `WP_SSH_PRIVATE_KEY` | Dedicated unencrypted deploy key, only if using key auth instead |

Configure exactly one authentication method. Set the environment variable `WP_SITE_URL` to the canonical HTTPS WordPress home URL (no trailing path changes). Set a **repository** Actions variable `WP_DEPLOY_ENABLED` only after the connection check succeeds; leave it absent or `false` until then.

4. In GitHub Actions → **Cupcake Content theme** → **Run workflow**, select `main`, then mode `check`. The check verifies the SSH identity, WordPress path and URL, the already active theme, Elementor, file permissions, required tools and website response. It does not install a theme or create a release. Test a real installation on staging first if available.
5. After reviewing the result and arranging a recent hosting backup, set the repository variable `WP_DEPLOY_ENABLED=true`. Run the workflow manually in mode `deploy` for the latest main commit, or merge the next approved PR. Protect `main` with required PR reviews and CI as appropriate. Do not enable multiple independent update mechanisms for this custom theme: if Git Updater is installed, disable its automatic updates **for this theme** when activating direct deployments. The traditional update plugin checks the source version, which is not the generated package version.

The deployment downloads the exact release asset over HTTPS on the server, verifies its SHA-256, backs up the *installed* theme files in a private temporary directory, and installs the ZIP using WP-CLI. It checks the active theme/version, regenerates Elementor CSS and verifies that the website responds. If the check or install fails after backup, it attempts to restore the previous theme and fails the workflow. If rollback cannot be verified, it keeps the backup and reports its location.

The automated rollback is limited to theme files; it is not a full database/hosting rollback. Do not put database migrations or content imports in this workflow. The existing Elementor content, layout, global settings, media and database are not synchronized from Git. Any normal WordPress/theme/plugin runtime behavior still applies. Never modify production theme files directly; use a PR. For emergency rollback, disable automatic deployment, select a previous release asset or hosting backup, and reinstall it deliberately.

References: [STRATO SSH/SFTP](https://www.strato.nl/faq/hosting/zo-gebruik-je-ssh-sftp/), [WP-CLI theme install](https://developer.wordpress.org/cli/commands/theme/install/), [Elementor CSS cache](https://developers.elementor.com/docs/cli/flush-css).

## Preview Image

WordPress reads the theme preview from `screenshot.png` in the theme root.
Recommended size: 1200 x 900 pixels.

## Development Notes

- Main stylesheet: `style.css`
- Additional styles: `assets/css/main.css`
- JavaScript: `assets/js/main.js`
- Elementor widgets: `inc/elementor/widgets/`

## License

This repository currently uses the license declared in `style.css`.
If you want stricter usage restrictions, replace it with a proprietary license and update the theme header accordingly.
