# Parmanu language reference

This is the initial design contract. Features are staged according to the [compiler plan](compiler.md). See [ownership](ownership.md) for parameter modes and [packages](packages.md) for source layout.

## Source and declarations

Files use UTF-8 and the extension `.pr`. Names are case-sensitive. Use `//` and `/* ... */` for ordinary comments and [ParmanuDoc](documentation.md) for API comments. A newline ends a complete statement unless syntax continues, including a leading method-chain dot. Semicolons can separate statements. A trailing semicolon discards an expression's value.

```parmanu
const LIMIT = 100
int count = 0
price := 19.99
let name = "Ada"
let int size = 4
```

Type-first declarations and `:=` create mutable bindings. `let` creates an immutable binding. `const` requires a compile-time value. All reads require definite initialization. Shadowing in a nested scope is allowed. Redeclaring a name in the same scope is an error.

Primitive types include `bool`, signed and unsigned integers of widths 8, 16, 32, 64, and 128 (`i32`, `u64`, etc.), machine-word `int` and `uint`, `f32`, `f64`, `byte` (u8), and `char` (Unicode scalar). Numeric narrowing requires an explicit conversion.

`string` is immutable UTF-8 text with owned or static storage. `&str` is a borrowed text view. Use `StringBuilder` for repeated construction. Interpolation supports expressions and formats such as `"{price:.2}"`. Double braces escape literal braces. Triple quotes delimit multiline strings. Standard output uses `io.print`, `io.println`, and `io.eprintln` from `"std/io"`.

## Functions

```parmanu
fn add(int a, int b) -> int {
    a + b
}

fn square(int x) -> int => x * x

fn coordinates() -> (int, int) {
    (10, 20)
}

fn connect(string host, int port = 8080, bool secure = false) {
    // Connect to the host.
}

let (x, y) = coordinates()
connect("localhost", secure: true)
```

Omit the return clause for procedures. The final expression supplies the result, including in branches. Use `return` for early exits. Parameters with defaults follow required parameters. Named arguments follow positional arguments. Use `_` to ignore a tuple element. Functions cannot overload on return type alone.

Closures use `x => x * 2`, `(a, b) => a + b`, or a block body. Capture by borrow where possible. Use `move () => work(data)` to transfer ownership of captures.

## Generics and arrays

All generic declarations and uses take angle brackets, including nested types, methods, constraints, and explicit type arguments. Built-in text is spelled `string`.

```parmanu
fn max<T: Ordered>(take T a, take T b) -> T {
    if a > b { return move a }
    move b
}

let best = max<int>(3, 7)
let groups = Map<string, List<User>>()
let values = [1, 2, 3, 4]
int[4] fixed = [10, 20, 30, 40]
let first = fixed[0]
let middle = fixed[1..3]
```

Square brackets are reserved for array types, literals, indexing, and slicing of arrays or their views. `T[N]` is a fixed array and `&T[]` a borrowed slice. Bounds are checked. A slice borrows its source. Use `list.get(i)` and `map.get(key)` for collections. No bracket-based generic syntax, attributes, or map literals.

In type position, consecutive closing angles close nested generic arguments. In expressions, recognize an explicit generic call when the angle list parses as types followed by a call. Parenthesize comparisons to disambiguate. Generic code specializes by default.

## Control flow and data

```parmanu
if age >= 18 {
    io.println("Adult")
} else {
    io.println("Minor")
}

for int i = 0; i < 10; i++ { io.println(i) }
for item in items { io.println(item) }
for running { process() }
for { break }

enum Shape {
    Circle(f64 radius)
    Rectangle(f64 width, f64 height)
}

fn area(Shape shape) -> f64 {
    switch shape {
        case Circle(r): 3.141592653589793 * r * r
        case Rectangle(w, h): w * h
    }
}
```

`for` is the only loop keyword. Ranges use `0..10` for an exclusive end and `0..=10` for an inclusive end. Switch supports values, comma-separated alternatives, ranges, variant patterns, and `default`. Cases never fall through. Expression switches and enum switches must be exhaustive.

### Calling Parmanu from C

Use an object target with one `.pr` file containing `package main` and one or more public functions. No entry point is required. The [C export example](../examples/ffi/math.pr) includes this function.

```parmanu
pub fn parmanu_mix(int a, int b, int c, int d) -> int {
	(a * b - c) / d
}
```

The matching C declaration uses `int64_t` from `<stdint.h>` for every argument and the result. For example, on Linux x64 run these commands from the repository root with the development compiler on your path.

```sh
parmanu build examples/ffi/math.pr -o math.o --target linux-x64-obj
cc -Wall -Wextra -Werror tests/ffi/caller.c math.o -o caller
./caller
```

The caller exits with status zero on success. Choose `linux-arm64-obj` for AArch64 ELF or `windows-x64-obj` for AMD64 COFF. Link the output with a C toolchain for the same target. The object needs no Parmanu runtime.

Use ASCII export names, zero to 16 required parameters and at most one result. The result and value parameters can be `int`, `f64` or small structs. Parameters may also borrow scalars, fixed arrays, slices or structs with `inout`. A body of up to 128 tokens can assign to `inout` parameters before its final expression. Expressions support parameters, integer and decimal literals, parentheses and `+`, `-`, `*`, `/`, `%`. Integer overflow and integer division by zero trap in the calling process. Package imports, calls to other Parmanu functions, checked errors, generics and raw pointer values are unsupported. These restrictions apply to object builds. Ordinary executable builds still require `main`.

### C procedures

Omit the arrow and result type to match C `void`. A [public procedure](../examples/ffi/procedures.pr) can finish after assigning to borrowed parameters or end with a call to another procedure. The [C caller](../tests/ffi/procedures.c) exercises both directions. Using a procedure as a value is a type error.

```sh
parmanu build examples/ffi/procedures.pr -o procedures.exe --link tests/ffi/procedures.c
./procedures.exe
```

### Calling C from Parmanu

An object build can call external C functions. Put declarations before the public functions and terminate each declaration with a semicolon. The [external call example](../examples/ffi/imports.pr) calls a C function inside another call.

```parmanu
extern "C" fn seed() -> int;
extern "C" fn combine_values(int a, int b, int c, int d) -> int;

pub fn evaluate(int n) -> int {
	seed() + combine_values(n, seed(), -3, n + 2)
}
```

Arguments are evaluated from left to right. Each external function accepts zero to 16 required parameters (scalars by value or `inout`, small structs by value, fixed arrays, slices and structs by `inout`) and returns void, a scalar or a small struct. Match `int` with `int64_t` and `f64` with `double` in C. The compiler checks the Parmanu declaration and call sites. You must ensure the C definition matches. A linker usually cannot detect a mismatched signature.

```sh
parmanu build examples/ffi/imports.pr -o imports.o --target linux-x64-obj
cc -Wall -Wextra -Werror tests/ffi/imports.c imports.o -o imports
./imports
```

Provide the definitions as C source, object files or libraries at link time. Unresolved calls fail when linking the executable. Only use trusted code. C functions run outside Parmanu’s ownership checks. Variadic functions and unwinding through a Parmanu frame are unsupported.

### Linking a C program

Use `--link` to compile Parmanu code and trusted C sources into a new executable. Install Zig on PATH for this option (tested with 0.14.1). The [Parmanu file](../examples/ffi/imports.pr) exports `evaluate` and declares two external functions. The [C file](../tests/ffi/imports.c) defines them and supplies `main`. Run from the repository root.

```sh
parmanu build examples/ffi/imports.pr -o demo.exe --link tests/ffi/imports.c
./demo.exe
parmanu build examples/ffi/imports.pr -o demo-arm --target linux-arm64 --link tests/ffi/imports.c
```

The first program exits with status zero when both calculations match. The second command cross-compiles for Linux ARM64. Choose `windows-x64`, `linux-x64` or `linux-arm64` before `--link`. Omit `--target` for the current host. Use an `.exe` suffix for Windows.

Public C exports keep the data types and expression limits of object files. With a Parmanu entry point, the input can also be a package directory.

### Linking multiple C files

Repeat `--link` once per input. The [two-source example](../examples/ffi/multiple.pr) calls `advance_value` from the first file and `first_value` from the second. It prints `42`.

```sh
parmanu build examples/ffi/multiple.pr -o multiple.exe --link tests/ffi/entry.c --link tests/ffi/arrays.c
./multiple.exe
```

Place `--target` before the first link argument. Quote paths containing spaces. The driver accepts up to 12 option and value pairs after the optional target. The complete driver command must fit in 8188 bytes, including quoting and separators.

### Linking static libraries

Use `--link` with C sources, precompiled objects (`.o` or `.obj`) and static archives (`.a` or `.lib`). The driver places the Parmanu object first, then passes your inputs in order. Put libraries after the objects that reference them. Only link trusted files built for the target architecture and ABI.

The following commands build the same example for Linux x64 using an object and a static library.

```sh
zig cc -target x86_64-linux-musl -c tests/ffi/entry.c -o entry.o
zig cc -target x86_64-linux-musl -c tests/ffi/arrays.c -o arrays.o
zig ar rcs libmeasure.a arrays.o
parmanu build examples/ffi/multiple.pr -o multiple --target linux-x64 --link entry.o --link libmeasure.a
./multiple
```

For Linux ARM64 use `aarch64-linux-musl` with `linux-arm64`. For Windows use `x86_64-windows-gnu` with `windows-x64` and an executable name ending in `.exe`. A filename extension alone does not guarantee ABI compatibility.

### Configuring the linker

Use `--link-dir` to add a search directory and `--link-lib` to request a library by name. For example, after building `entry.o` and `libmeasure.a` above, run the following from the same directory.

```sh
parmanu build examples/ffi/multiple.pr -o measured --target linux-x64 --link entry.o --link-dir . --link-lib measure --link-option gc-sections
./measured
```

The driver passes `-L.` and `-lmeasure` to Zig. Supply a bare name without a path, prefix or extension. Library search follows the target toolchain’s rules. Use an explicit `--link` archive path to select a particular file. A named library can be the only link input.

| Option | Meaning |
| --- | --- |
| `--link-option gc-sections` | Ask the linker to discard unreferenced sections. |
| `--link-option no-gc-sections` | Ask the linker to retain unreferenced sections. |

These options affect the binary at link time. They do not enable runtime garbage collection. Specify at most one section policy or leave it out for the linker default. The driver rejects raw flags and response files. Use the standalone object targets and your own linker for other settings.

Use a fresh output path in a trusted writable directory. The compiler reserves `OUTPUT.link` for temporary files. Linux requires hard-link support on that filesystem. Paths must fit in 1500 UTF-8 bytes and cannot start with `-` or `@` or contain control characters or double quotes.

### Calling C from Parmanu main

To start in Parmanu, define `fn main()` after the external declarations and omit `main` from the C file. Build the [Parmanu entry point](../examples/ffi/entry.pr) with its [C helper](../tests/ffi/entry.c) from the repository root.

```sh
parmanu build examples/ffi/entry.pr -o entry.exe --link tests/ffi/entry.c
./entry.exe
```

The example prints `42` and exits successfully. The loop lends a mutable integer to C using `advance_value(&total, 2)`. The loan lasts through the call. Reading `total` again in the same argument list is an error. The C helper must respect the lifetime of the pointer.

A linked entry takes no parameters and has no result, generic parameters or checked errors. A bare `return` or reaching the closing brace exits with status zero. Declare C functions after imports and before Parmanu helpers. Runtime code can call them with `int` or `f64` arguments, including `inout`, mutable `int` arrays and either a scalar result or no result. Calls into C are unavailable inside scoped workers.

### Lending integer arrays to C

Pass an entire mutable local `int` array with `&`. A parameter declared `inout int[3]` requires exactly three elements and passes one `int64_t *`. An `inout int[]` parameter accepts any supported array length and passes the pointer followed by an `int64_t` element count. The [array example](../examples/ffi/arrays.pr) lends two arrays to a [C function](../tests/ffi/arrays.c) and reads the changes after it returns.

```sh
parmanu build examples/ffi/arrays.pr -o arrays.exe --link tests/ffi/arrays.c
./arrays.exe
```

Expected output

```text
true
3 6 1
10 5 6 7
10
```

The loan begins when the argument is evaluated. Passing the same array twice or reading it in a later argument is an error. The C function must stay within bounds, release access on return and never save or free the pointer. Local slices, immutable arrays and other element types cannot be lent this way. Converting between the local and C element orders takes time proportional to the array length.

### Using the runtime in linked programs

A private `fn main()` uses the ordinary Parmanu runtime. Its body and private helpers have no special 128-token limit. They can import `std/io` and `std/text`, use collections and classes, and handle checked errors. The [runtime example](../examples/ffi/runtime.pr) calls C through a helper, transforms a list, and prints a Unicode label from a method.

```sh
parmanu build examples/ffi/runtime.pr -o runtime.exe --link tests/ffi/entry.c
./runtime.exe
```

Expected output

```text
योग: 52
2
ready
```

In a single linked file, top-level `pub fn` declarations are C exports. Keep helpers private for calls from Parmanu. A prefix of empty-body structs immediately before external declarations or public functions describes C layouts for those exports. Declare ordinary Parmanu structs after the external declarations. The two layouts are separate.

### Linking a package directory

Build the [meter package](../examples/ffi/meter/main.pr) with its [C helper](../tests/ffi/entry.c). The executable prints `42`.

```sh
parmanu build examples/ffi/meter -o meter.exe --link tests/ffi/entry.c
./meter.exe
```

A directory must supply a Parmanu entry point. Normal module discovery, lock checks and file-local imports apply. In a directory, `pub fn` retains its package visibility. Place private `extern "C"` declarations immediately after imports in any file. Sibling files in that package can call them regardless of file order. Imported packages can declare their own C functions. Declare each C symbol once across the build and share it through a Parmanu wrapper.

### Mixing integers and doubles

The [mixed C example](../examples/ffi/mixed.pr) receives alternating doubles and integers, calls C with the arguments in a different order, and returns a double. For example, `weighted(1.25, 6, -2.5, 4)` returns `-2.0`. Use `1.0` for an `f64` parameter. The compiler rejects an `int` argument such as `1` in that position. Remainder (`%`) requires integers.

```sh
parmanu build examples/ffi/mixed.pr -o mixed.o --target linux-x64-obj
cc -Wall -Wextra -Werror tests/ffi/mixed.c mixed.o -o mixed
./mixed
```

Use the same target choices as for integer calls. The C prototype must match the order and types exactly.

The [stack argument example](../examples/ffi/stack.pr) passes 16 values to C, including a nested call. The compiler chooses registers and stack slots for each target. Keep parameters in declaration order in the matching C prototype. The 16-parameter limit applies to both imports and exports.

```sh
parmanu build examples/ffi/stack.pr -o stack.o --target linux-x64-obj
cc -Wall -Wextra -Werror tests/ffi/stack.c stack.o -o stack-test
./stack-test
```

### Borrowing C scalars

Use `inout int` for `int64_t *` and `inout f64` for `double *`. The [payment example](../examples/ffi/loans.pr) updates both values and lends them to C with `adjust(step, &amount, &count)`. The final expression reads the updated count after the call returns.

```sh
parmanu build examples/ffi/loans.pr -o loans.o --target linux-x64-obj
cc -Wall -Wextra -Werror tests/ffi/loans.c loans.o -o loans
./loans
```

Each pointer must refer to a distinct, initialized, writable scalar for the entire call. Exported functions trap on null, misaligned or duplicate addresses before making changes. C code must guarantee valid storage and exclusive access. An external C function must release its access when it returns and must never retain or free the pointer. See the [loan rules](ownership.md#calls).

### Borrowing fixed C buffers

Use `inout int[N]` for a writable buffer of `int64_t` values or `inout f64[N]` for a writable buffer of doubles. In object builds, `N` is a decimal integer from 1 to 448. Each buffer uses one C pointer argument. No length travels with the pointer.

The [buffer example](../examples/ffi/buffers.pr) updates `values[index]` and passes the entire buffer to C with `total(&values)`. A second function reads from one buffer and writes to another.

```sh
parmanu build examples/ffi/buffers.pr -o buffers.o --target linux-x64-obj
cc -Wall -Wextra -Werror tests/ffi/buffers.c buffers.o -o buffers
./buffers
```

Parmanu checks the element type and exact length when forwarding a loan. It traps on a negative index or an index at least `N`. The C caller must provide at least `N` initialized, writable, aligned elements. The compiler cannot check the actual allocation size. Borrowed ranges may touch at their boundaries but cannot overlap, including with scalar loans. The C callee must stay within the declared range and must never retain or free the pointer.

### Borrowing dynamic C buffers

Use `inout int[]` or `inout f64[]` when the caller supplies the length. Each slice occupies two consecutive C argument slots, a writable pointer followed by an `int64_t` count of elements. The 16-parameter limit counts both slots. For example, the [dynamic buffer example](../examples/ffi/slices.pr) exports `adjust_last` with this C prototype.

```c
int64_t adjust_last(int64_t *items, int64_t length, int64_t delta);
```

Read the element count with `items.len`. The property works on both fixed and dynamic buffers. Pass `&items` to an external slice parameter to forward its pointer and count together. A fixed buffer can supply a slice of the same element type. A dynamic slice cannot satisfy a fixed parameter.

```sh
parmanu build examples/ffi/slices.pr -o slices.o --target linux-x64-obj
cc -Wall -Wextra -Werror tests/ffi/slices.c slices.o -o slices
./slices
```

The caller must provide a non-null, eight-byte-aligned pointer even for an empty slice. Empty slices occupy no elements and may share an address. Accessing any element of an empty slice traps. Negative lengths, lengths above `2^60 - 1`, address wraparound and overlapping nonempty loans trap before the body runs. C callers must still guarantee enough initialized, writable storage for the supplied length.

### Borrowing C structs

In an object build, declare structs before external and public functions. Write `struct Point(pub f64 x, pub f64 y) {}` and pass `inout Point point` to match a C `struct point *`. The [nested reading example](../examples/ffi/records.pr) updates `reading.position.x` and passes the whole record to C using `&reading`.

Use a nonempty field list with public `int`, `f64` or previously declared struct fields, and an empty body. The matching C struct must have the same field order, types and natural alignment. Each scalar occupies eight bytes. Nested structs are embedded inline without Parmanu type tags. Avoid packed layouts, bit fields and unions.

```sh
parmanu build examples/ffi/records.pr -o records.o --target linux-x64-obj
cc -Wall -Wextra -Werror tests/ffi/records.c records.o -o records
./records
```

A struct loan covers every byte of the record. The C caller must supply valid, writable storage for the entire call. Passing a second writable pointer into the same record traps on entry. A forwarded struct must have the declared type even when another struct has the same layout.

### Passing small C structs by value

A struct containing one or two eight-byte scalar fields can cross the C boundary by value. An embedded struct counts toward this total. The [by-value example](../examples/ffi/values.pr) passes a pair of doubles and a mixed integer and double record. Use the corresponding C struct type directly in the C prototype.

The Parmanu parameter is read-only. To send a copy to C, pass the named parameter without `&`. Passing an `inout` record to a value parameter copies its fields at that point in argument evaluation. Changes to the C copy do not affect the original. Structs larger than 16 bytes require `inout`. A two-word struct uses two of the 16 compiler argument slots on all targets.

```sh
parmanu build examples/ffi/values.pr -o values.o --target linux-x64-obj
cc -Wall -Wextra -Werror tests/ffi/values.c values.o -o values
./values
```

### Returning small C structs

An object function can return a struct containing up to two eight-byte scalar fields. The [struct result example](../examples/ffi/results.pr) shows three forms. Construct a result with fields in declaration order, return a named parameter of the same type, or forward an external C result as the final expression.

```parmanu
struct Point(pub f64 x, pub f64 y) {}

pub fn swap_axes(f64 x, f64 y) -> Point {
	Point(y, x)
}
```

Use the struct itself as the result type in the C prototype. The compiler handles any hidden result pointer required by the platform. Returning an `inout` parameter copies its current fields. No borrowed address escapes. For nested fields in a constructor, supply a named parameter of the matching type. External struct results cannot be used as intermediate expressions.

```sh
parmanu build examples/ffi/results.pr -o results.o --target linux-x64-obj
cc -Wall -Wextra -Werror tests/ffi/results.c results.o -o results
./results
```

### Scoped tasks

A `spawn worker(&value)` statement lends a mutable integer to a native worker until the end of the enclosing block. Workers accept multiple positional scalar inputs and `inout` loans. A `Channel<T>` parameter shares a scoped FIFO queue with a default capacity of one. The native payload types are `int`, `bool` and `char`. Channels support [blocking operations and closure](ownership.md#blocking-operations-and-closure). Use `for value in queue` to drain messages until closure or cancellation. A `scope { ... }` statement introduces an explicit join point. See [scoped native tasks](ownership.md#scoped-native-tasks) for worker restrictions and cleanup rules.

## Absence and failure

Safe code has no null value. `Optional<T>` is a closed generic enum with `Some(T)` and `None`. `T?` abbreviates the same type. Use `if let`, exhaustive switch, optional chaining, or a lazy fallback.

```parmanu
fn find_user(int id) -> Optional<User> {
	if id == 1 { return Some(User("Ada", 25)) }
	None
}

if let user = find_user(1) { io.println(user.name) }
let name = find_user(2)?.name ?? "Guest"
```

An optional access such as `candidate?.age_after(years())` evaluates the receiver once. When it is absent, the method and its arguments are skipped and the result is `None`. When present, an ordinary result becomes `Some(value)` and an already optional result keeps its existing tag. Chaining preserves field visibility and permits only read-only methods. See [the runnable example](../examples/chaining.pr).

### Reading and creating text files

With `import "std/io"`, `io.read_text(path)` reads a file into an immutable
`string`. Relative paths start at the process working directory. Empty files
return `""`. The reader preserves line endings and any UTF-8 byte order mark.
An invalid path, a failed read, invalid UTF-8 or a [runtime limit](status.md)
raises the checked error `FileError`.

```pr
fn load_config(string path) -> string throws FileError {
	io.read_text(path)?
}
```

Use `let config = io.read_text("config.txt") catch ""` when an empty
configuration is appropriate for every failure.

Use `io.create_text(path, contents)` to create a new file. It returns the
number of UTF-8 bytes written as an `int`, including zero for empty text.
It adds no newline. An existing path raises `FileError` and stays untouched.
A write or close failure can leave a partial file at a newly created path.

```pr
fn save_report(string report) -> int throws FileError {
	io.create_text("report.txt", report)?
}
```

Use `io.append_text(path, contents)` to add UTF-8 text to an existing file.
It returns the number of bytes added as an `int` and adds no newline of its
own. A missing file raises `FileError` even for empty contents. A write or
close error may leave part of the text appended. Retrying can duplicate it.

```pr
fn log_start() -> int throws FileError {
	io.append_text("app.log", "started\n")?
}
```

Use `io.overwrite_text(path, contents)` to truncate an existing file and
write new UTF-8 text. It returns the number of bytes written as an `int`.
Empty contents clear the file. A missing path raises `FileError` without
creating a file.

**Overwriting happens in place.** The old contents are lost as soon as the
file opens successfully. A write or close failure can leave an empty or
partially written file. Avoid this operation when you need an atomic update.

```pr
fn clear_log() -> int throws FileError {
	io.overwrite_text("app.log", "")?
}
```

### Declaring checked errors

Checked errors use declared error types implementing `Error`. A function can list multiple errors after `throws`. The compiler lowers success and failure to a tagged result. Ordinary tuples remain available for independent values.

```parmanu
class DivideByZero implements Error {
    pub fn message() -> string { "Division by zero" }
}

fn divide(int a, int b) -> int throws DivideByZero {
    if b == 0 { throw DivideByZero() }
    a / b
}

fn calculate() -> int throws DivideByZero {
    let value = divide(10, 2)?
    value * 5
}

fn main() {
    let fallback = divide(10, 0) catch 0
    try {
        io.println(calculate())
    } catch DivideByZero e {
        io.eprintln(e.message())
    }
}
```

Use postfix `?` to propagate declared failures, inline `catch e { ... }` or `catch value` for local recovery, and typed catches for a `try` block. Handle all possible errors or explicitly propagate them. Unhandled checked calls are compile errors. A throwing entry point reports failure and exits unsuccessfully. Unchecked invariant violations panic and terminate by default.

## Objects

A recursive object can own a child through an `Optional<Box<T>>` field. Use `None` for an absent child. See [recursive boxed fields](ownership.md#recursive-boxed-fields) for construction, borrowing and destruction.

```parmanu
interface Printable {
    fn display()
}

class User(pub string name, pub int age) implements Printable {
    pub fn display() { io.println(self.name) }
    pub mut fn birthday() { self.age++ }
}

class Animal(protected string name) {
    pub virtual fn speak() { io.println(self.name) }
}

class Dog(string name) extends Animal(name) {
    pub override fn speak() { io.println("{self.name} says woof!") }
}
```

Structs and classes have value semantics and methods. Only classes support inheritance. A class has at most one base and can satisfy multiple interfaces. Primary constructor parameters with visibility modifiers declare fields. Plain parameters are constructor inputs. Storing a non-copyable input by value consumes it. Explicit constructors use `fn init(...)` and initialize the base through `super.init(...)` before using derived fields.

Visibility defaults to the package. `pub` exports, `private` restricts access to the declaring type, and `protected` includes subclasses. Interface requirements are public. Matching public methods satisfy an interface implicitly. An explicit `implements` triggers verification at declaration. Default method conflicts require an explicit implementation.

Dispatch is static unless a virtual method or dynamic interface is requested. Overrides require `override`. Use `&dyn Printable` for runtime interface dispatch and `T: Printable` for generic specialization. Implicit derived-to-base value slicing is forbidden.

## Collection operations

LINQ-style methods extend `Iterable<T>` through imported extensions. Arrays, lists, sets, maps, strings, ranges, streams, and user collections can provide iteration.

```parmanu
let total = numbers
    .where(x => x > 0)
    .select(x => x * 2)
    .sum()
```

Filtering and mapping are lazy. Terminals such as `sum`, `any`, `first`, and `toList` drive evaluation. Empty searches return an optional. Sorting, grouping, joins, and materialization may allocate. Borrowed iteration preserves source lifetimes. Collecting references does not extend those lifetimes.

Planned extensions include named `extend` blocks on types, computed properties, `comptime fn`, and built-in `test` and `bench` blocks. Their detailed lowering is deferred.
