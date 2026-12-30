# Contribute to demo-harbour

Thank you for your interest in contributing.

## Set Up Your Environment

1. Install the tools listed in the [README](README.md#before-you-begin).
1. Clone the repository and start the cluster:

   ```sh
   git clone https://github.com/kavisek/demo-harbour.git
   cd demo-harbour
   make start
   ```

## Make a Change

1. For anything larger than a small fix, open an issue first to agree on the
   approach.
1. Fork the repository and create a branch:

   ```sh
   git switch -c feat/my-change
   ```

1. Make your change. Write commit messages in the
   [Conventional Commits](https://www.conventionalcommits.org/) style.
1. Test your change on a new cluster:

   ```sh
   make stop
   make start
   ```

   > **Caution:** `make stop` permanently deletes all data in the cluster.

   The change works if `make start` finishes and lists every service as
   `active`.

1. Open a pull request against `main` and fill in the template.

## Code of Conduct

This project follows the [Code of Conduct](CODE_OF_CONDUCT.md). By
participating, you agree to uphold it.

## License

By contributing, you agree that your contributions are licensed under the
project's [license](LICENSE).
