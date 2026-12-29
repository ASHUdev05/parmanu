# ParmanuDoc

Run `.\parmanu.ps1 doc examples/shop target/shop.html` to render a local reference or `.\parmanu.ps1 doc examples/shop --check` to check exported summaries, parameters, value returns, and declared errors. The initial generator escapes HTML and preserves the comment text. Rich markup, link resolution and symbol lookup remain planned.

ParmanuDoc uses JavaDoc-style block comments. Place a `/** ... */` block immediately before a declaration. Indentation and conventional leading stars are stripped. The first paragraph is the summary. Additional paragraphs support Markdown, fenced examples, and inline symbol links.

```parmanu
/** Provides integer arithmetic with checked failures. */
package arithmetic

/**
 * Divides two integers, truncating toward zero.
 *
 * See {@link DivideByZero} for the zero-divisor error.
 *
 * @param a Dividend.
 * @param b Divisor.
 * @return The integer quotient.
 * @throws DivideByZero When b is zero.
 * @example
 *     let result = divide(12, 3) catch 0
 *     assert(result == 4)
 * @since 0.1.0
 */
pub fn divide(int a, int b) -> int throws DivideByZero {
    if b == 0 { throw DivideByZero() }
    a / b
}
```

## Tags

| Syntax | Meaning |
| --- | --- |
| `@param name text` | Describe an argument, including mutation or transfer where relevant. |
| `@param <T> text` | Describe a generic parameter. |
| `@return text` | Explain the result, tuple order, absence, and any borrowed source. |
| `@throws Type text` | Give the condition for each declared checked error. |
| `@panic text` | Describe a possible unchecked failure. |
| `@example` | Start an indented Parmanu example. |
| `@see symbol` | Link a related declaration. |
| `@since version` | Record the first release. |
| `@deprecated text` | Give the replacement and migration guidance. |
| `{@link Type.method}` | Resolve a symbol in the declaration's scope. |
| `{@code text}` | Display literal code. |

Block tags begin on their own lines. Continuation lines belong to the preceding tag. A package may have one package comment in any source file. Documentation follows the declaration across files within the package. Preserve source locations for diagnostics.

## Planned commands

- `parmanu doc` generates local HTML for the module's public API, organized by package, type, and member.
- `parmanu doc arithmetic.divide` prints one symbol's signature and documentation.
- `parmanu doc --check` validates public summaries, parameter and type parameter coverage, non-void returns, declared errors, duplicate tags for the same parameter or error, and unresolved links. Report diagnostics with file and line numbers. Exit unsuccessfully on violations.

Render generic angles literally in signatures and code. Escape raw HTML and do not execute examples during rendering. Compile examples separately once the compiler supports them. Documentation never changes program behavior.
