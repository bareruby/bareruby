## [Unreleased]

- Add the `bareruby` executable with the options `--help` (`-h`) and `--version` (`-v`)
- Add the `target list` command, which lists the machines and the bindings that users can choose
- Add the `new` command, which creates a project with a sample program that blinks an LED
- Add the `target add` command, which registers a target in `config/target.yml` from options
- Add the `target remove` command, which removes a target from `config/target.yml`
- Add the `target edit` command, which changes the name or the program of a target in `config/target.yml`
- Let `target add`, `target edit`, and `target remove` ask questions in a terminal when options are missing
- Write paths outside ASCII from the options of `target add` and `target edit` as they are in the C locale too
- Exit with the status 130 and without a backtrace when users press Ctrl+C during a command
- Create a `.gitignore` in the projects of `new`, which keeps the directories of generated files out of git
- Delete the generated files of a target in `target edit` and `target remove`
- Add the `build` command, which builds the programs of the targets from their compiled files and puts them in `build/`
- Stop `target add`, `target edit`, `target remove`, and `build` before they change files when `config/target.yml` has a name that cannot be used or that two targets share

## [0.1.0] - 2026-09-22

- Initial release
