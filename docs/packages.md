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
inside the directory, in UTF-8 filename order. Linked entries and unrelated
subdirectories are skipped. Each root file starts with `package main` and
can import `"std/io"` and `"std/text"` separately or as a group. Function
bodies may call functions in later files. Types and constants still need
to be declared before use. Source diagnostics use the original file's
path, byte offset, line and Unicode scalar column.

Without a manifest, up to 512 files share 1,047,152 bytes of staging space,
including the UTF-8 path and three bytes of bookkeeping per file. Build
and test require `-o` and support `--target`. Test emits a separate executable.
The wrapper uses this native path for all directories.
After resolving any module imports, `.\parmanu.ps1 run PATH` delegates
execution to the native compiler. Supply an explicit output path to the
wrapper if you need it to retain the executable.

### Local imports

Pass the directory containing `parmanu.mod` to the standalone compiler.
The PowerShell wrapper passes modules directly to the native compiler. This preserves file-local
aliases, original diagnostic locations and package visibility checks.
Try the [shop module](../examples/shop) from the repository root.

```sh
parmanu check examples/shop
parmanu run examples/shop
parmanu build examples/shop -o shop.exe
```

The manifest starts with `module github.com/nyad/shop`. The following
alternative to its `main.pr` uses a file-local alias and prints `42`.

```pr
package main

import (
	"std/io"
	bills "github.com/nyad/shop/services/billing"
)

fn main() {
	io.println(bills.total(20, 2))
}
```

The compiler follows imports transitively within the named module. Each
imported file declares the final directory name, such as `package billing`.
The directory name is also the default qualifier. Only `pub fn` declarations
can be called from another package. The private `fee` function remains
available to every file in `billing`. Different packages can use the same
function name. Import cycles and duplicate qualifiers are errors.

### Imported enums

The [signals example](../examples/signals) exports `pub enum Signal` from
the `wire` package. A public enum exports its variants. With the file-local
import `import w "example.org/signals/wire"`, use `w.Signal` as the type,
`w.Message("hello")` to construct a payload and `w.Stop` for an empty variant.
Use the same qualifier in switch patterns. Try `parmanu run examples/signals`.

Types from distinct packages remain distinct even with identical names and
variants. A private enum cannot appear in the signature of a public module
function. The compiler checks dependencies before their importers. Declare
enums before signatures that use them within the same package. The current
limit is nine enums per program with up to 40 variants each.

### Imported classes and structs

Run `parmanu run examples/accounts` with the standalone compiler. The
[accounts example](../examples/accounts) prints `42`. It constructs a
`bank.Account` through its public initializer and a `bank.Credit`
struct through its public field. Both values implement `contracts.Balance`.

Use `pub class` or `pub struct` to export the type. Mark each field or
method intended for callers outside the package with `pub`. This includes
`fn init`. Without an explicit initializer, callers outside the package
can construct a value only if every field is public. Optional access
checks the same visibility rules as ordinary access. Public signatures
cannot expose private object types.

### Imported interfaces

Export an interface with `pub interface Balance`. Its requirements are
public. The accounts example uses `implements contracts.Balance` to
check the class at its declaration. The struct satisfies the same interface
implicitly through its public `available` method. The compiler checks
both signatures, including receiver mutability and checked errors.

Import aliases also work in `&dyn c.Balance` parameters. The example
passes both values to `c.read`, which dispatches to the matching method
at runtime. If an implementation previously used a package-local method,
add `pub` to that method even when the interface is in the same package.

### Imported base classes

Run `parmanu run examples/meters` to try [cross-package inheritance](../examples/meters).
The example imports `units` as `u` and declares
`class OffsetMeter(int reading, int offset) extends u.Meter(reading)`.
The inherited `raw()` method reads the protected field and returns `40`.
Passing the same object to `u.measure` calls the subclass's public override
of `value()` and returns `42`.

Export the base with `pub class`. Forward its fields first, matching their
names, types and order. Only public and protected base fields can be
forwarded across packages. Forwarding preserves their original visibility.
Use `pub override fn` for public virtual methods. A package-local method
cannot be overridden outside its package.

The current compiler supports positional base construction. It rejects
bases with explicit initializers, even in the same package, because
`super.init` is not implemented. Code that previously skipped a base
initializer must construct that class directly or use a positional base.

### Module limits

Declare tests in the root package. Imports cannot traverse links, `..`, `vendor` or nested
modules. Native builds also resolve explicitly locked dependencies. Run
[`verify-lock`](#checking-a-dependency-lock) separately to validate dependency metadata.
Use [the native installer](#installing-git-dependencies) to add Git dependencies.

With a manifest, 512 source files share 1,027,152 bytes of staging space
including each UTF-8 source path and four bytes of bookkeeping per file.
The current limits are 64 packages including the root, 255 bytes per
module or import path and 1,024 local import declarations.

### Modules and dependencies

From a new project directory, run `parmanu init github.com/owner/project`.
The standalone compiler creates a UTF-8 `parmanu.mod` with the module path
and `parmanu 0.1.0`. It refuses to replace an existing file. No network
access or Git installation is required. The wrapper's `init` command calls
the same compiler command.

Use up to 255 UTF-8 bytes. Separate nonempty name components with dots
or slashes. Components accept Unicode identifier continuation characters
and hyphens. The directory names `vendor` and `.git` are reserved.
After adding a main package, run `parmanu run .`.

### Installing Git dependencies

Run these commands at the module root, substituting your library and tag.
The second form reads a local repository, including paths with spaces.

```sh
parmanu get github.com/owner/library@v1.0.0
parmanu get github.com/owner/library@v1.0.0 "../local library"
```

The standalone installer invokes Git on PATH directly. By default it
clones `https://github.com/owner/library.git` using your Git configuration.
The optional local path replaces the clone URL. Use a tag or a full Git
SHA-1 commit ID. Keep credentials in Git's credential manager. The declared
module must match the requested path, even for a local source. The wrapper
form `parmanu.ps1 get` forwards the same arguments.

The installer creates a private staging directory under `vendor`, makes a
bare clone and reads the selected commit's Git tar archive of `.pr` files
and manifests. It checks the module name, computes a checksum, and publishes
a snapshot under the full commit ID. Existing snapshots must match before
reuse. It stages both metadata files and restores the original manifest if
lock replacement fails. The two replacements are separate filesystem
operations. Run only one install per project at a time. After an interruption,
check both files with `parmanu verify-lock .` before continuing.

Run `get` again with another tag to update one dependency. Old snapshots
are retained. Install transitive modules explicitly in the root project.
The current installer accepts a filtered Git tar archive smaller than 1 MiB
and individual source files up to 897,152 bytes. Use regular files with
portable names. It rejects linked sources. For a larger library, split
the sources into smaller modules before using the native installer.

The prototype writes one `require MODULE VERSION` line per dependency and records a JSON array of module, version, resolved commit and SHA-256 source digest in `parmanu.sum`. Checked sources live under `vendor/COMMIT`. Before resolving imports the compiler checks every requirement offline, including
dependencies unused by the current package. Each module must occur exactly once
in each file with the same version. A full commit requirement must match the
resolved commit. The compiler checks the digest and module declaration of each
vendor snapshot once per build. Tags are not queried again during a build.
Restore matching files from version control or run an explicit `get` for a
changed version. Builds never repair the lockfile.

### Vendor checksums

`parmanu digest DIR` computes the existing vendor checksum offline. The
compiler hashes each regular file with SHA-256 and sorts slash-separated
relative paths in UTF-16 ordinal order for compatibility with existing
locks. Each listing line contains the uppercase hex hash, one space, the
UTF-8 path and a line feed. The command prints the uppercase SHA-256 of
that listing. It does not consult the manifest or follow links.

The native implementation uses the compiler's directory and input limits.
Keep individual files below 1 MiB and use at most 4,096 files with a
combined path and hash index below 897,152 bytes. Use valid UTF-8 paths
without line breaks. Larger snapshots accepted by the old wrapper must
be reduced and pinned again before switching to this verifier.

### Checking a dependency lock

Run `parmanu verify-lock .` from a module root. The command checks the
manifest and lock metadata offline without compiling the project or
reading vendor contents. On success it prints the checked JSON array,
or `[]` if there are no requirements and no lockfile. On failure it
exits with an error and leaves both files alone.

Native directory builds perform the same checks before reading vendor files. The verifier
accepts the installer format with up to 1,024 single-line requirements.
Each JSON object has exactly four literal UTF-8 string fields in any
order, named `module`, `version`, `commit` and `digest`. Commits use
40 lowercase hexadecimal digits and digests use 64 uppercase digits.
If you hand-edited an older lock with JSON escapes, extra fields or
comments, restore the installer-generated file or convert it to this
format. Use one `require MODULE VERSION` per line instead of the planned
group syntax below.

### Offline builds

Run `parmanu check .`, `build`, `run` or `test` at the project root. Local
imports take precedence. For other paths, the longest locked module prefix
at a directory boundary selects the snapshot. The compiler checks the
snapshot's declared module and checksum before importing its root or
subpackages. Keep every dependency, including transitive imports, pinned
in the root manifest. There is no implicit version selection or network
access. File-local aliases, visibility and cycle checks apply across modules.
The lock metadata and largest checksum listing share a 1 MiB workspace.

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

The native installer resolves tags and commit revisions directly through Git. Grouped requirements and automatic version selection remain planned. No mandatory registry or proxy.

Commit `parmanu.sum` alongside the manifest. Record the resolved transitive graph, full commit IDs, and source checksums. Ordinary locked builds verify pinned content and reject mismatches. Only explicit dependency operations change selected revisions. Cached or vendored sources enable offline builds. A first download still requires trust in the chosen repository. Version conflict resolution and the exact lockfile encoding need a specification before the package manager milestone.
