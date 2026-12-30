# Directory packages and Git modules

## Available commands

The standalone compiler accepts a directory for `check`, `run`, `build` and
`test`. Try the [answer example](../examples/answer) from the repository root.

```sh
parmanu check examples/answer
parmanu run examples/answer
parmanu build examples/answer -o answer.exe
parmanu test examples/answer -o answer-tests.exe
```

Each command processes regular files ending in lowercase `.pr` directly
inside the directory, in UTF-8 filename order. Subdirectories and linked
entries are skipped. Each file starts with `package main` and can import
`"std/io"` and `"std/text"` using separate import statements. Function
bodies may call functions in later files. Types and constants still need
to be declared before use. Source diagnostics use the original file's
path, byte offset, line and Unicode scalar column.

This mode needs no manifest and does not resolve external imports or read
vendor locks. Up to 512 files share 1,047,152 bytes of staging space,
including the UTF-8 path and three bytes of bookkeeping per file. Build
and test require `-o` and support `--target`. Test emits a separate executable.
The wrapper uses this native path for directories without `parmanu.mod`.
After resolving any module imports, `.\parmanu.ps1 run PATH` delegates
execution to the native compiler. Supply an explicit output path to the
wrapper if you need it to retain the executable.

### Modules and dependencies

Use `.\parmanu.ps1 init github.com/owner/project` in the project root and `.\parmanu.ps1 run .` to build a directory. Install a dependency explicitly with `.\parmanu.ps1 get github.com/owner/library@v1.0.0`. An optional final argument supplies a local Git repository. Git is used during installation only. Install transitive modules explicitly for now.

The prototype writes one `require MODULE VERSION` line per dependency and records a JSON array of module, version, resolved commit and SHA-256 source digest in `parmanu.sum`. Checked sources live under `vendor/COMMIT`. The wrapper verifies vendored contents offline. It qualifies module symbols using a token pass. Qualified imports inside interpolated strings, complex shadowing and all Unicode identifiers in package names are not fully supported.

## Target design

A module is a versioned repository or local project rooted at `parmanu.mod`. A package is one directory of source files. Its import path is the module path followed by its relative directory path, joined with forward slashes.

```text
shop/
  parmanu.mod
  parmanu.sum
  main.pr
  models/
    user.pr
    order.pr
  services/
    billing/
      invoice.pr
```

For module `github.com/nyad/shop`, both files in `models/` start with `package models` and share package-level declarations. The directory determines membership. The package line checks the leaf name. The executable root uses `package main`. A library root uses its module's final path segment.

```parmanu
package main

import (
    "std/io"
    "github.com/nyad/shop/models"
    "github.com/nyad/shop/services/billing"
)

fn main() {
    let user = models.User("Ada", 25)
    io.println(billing.summary(user))
}
```

Here the example assumes an exported `User` constructor and `summary` function. Imports are file-local. The default qualifier is the final segment. Resolve collisions with `import bills "github.com/nyad/shop/services/billing"`. Only `pub` declarations cross package boundaries. Parent and child packages have no implicit access to each other. Intermediate directories need no files. There is no module tree to declare, index file, or re-export requirement. Reject cycles and mixed package names.

## Dependencies

Example `parmanu.mod` with an illustrative dependency

```text
module github.com/nyad/shop

parmanu 0.1.0

require (
    github.com/example/http v1.2.0
)
```

The planned CLI uses `parmanu init github.com/nyad/shop` and `parmanu get github.com/example/http@v1.2.0`. Resolve tags or commit revisions directly through Git. Support private repositories using the user's Git configuration, self-hosted remotes, and local paths. No mandatory registry or proxy.

Commit `parmanu.sum` alongside the manifest. Record the resolved transitive graph, full commit IDs, and source checksums. Ordinary locked builds verify pinned content and reject mismatches. Only explicit dependency operations change selected revisions. Cached or vendored sources enable offline builds. A first download still requires trust in the chosen repository. Version conflict resolution and the exact lockfile encoding need a specification before the package manager milestone.
