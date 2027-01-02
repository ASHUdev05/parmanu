# Ownership and safety

Each resource has one owner unless explicitly shared. Scalars copy. Owned collections and ordinary class instances move. Moving invalidates the source until reinitialized. Deep copies require an explicit operation such as `clone()`. A value's ownership does not dictate its physical location. The compiler may keep it in registers, on the stack, or in place.

## Calls

| Parameter | Call | Effect |
| --- | --- | --- |
| `User user` | `display(user)` | Read-only borrow for non-copyable values |
| `inout User user` | `rename(&user)` | Exclusive borrow of a mutable binding |
| `take User user` | `save(move user)` | Ownership transfer |
| `take User user` | `save(User("Ada", 25))` | Direct transfer of a temporary |

Copyable values pass by value unless explicitly borrowed. Ordinary methods borrow their receiver. A `mut fn` requires exclusive access. A named non-copyable argument passed to an owning constructor field also requires `move`. Returning an owned local transfers it. A borrowed parameter cannot be returned as an owned value without creating an independent value.

In [C object builds](language.md#borrowing-c-scalars), only an incoming `inout` scalar, [fixed buffer](language.md#borrowing-fixed-c-buffers), [dynamic slice](language.md#borrowing-dynamic-c-buffers) or [C struct](language.md#borrowing-c-structs) may be forwarded as an exclusive argument. A loan begins when its argument is evaluated and ends when the call returns. While it is active, later arguments cannot read or borrow that value, even inside nested calls. A value parameter cannot be passed by address. A buffer loan covers the length and every element until the call returns. Pointer results are unsupported.

## Borrow checking

Allow any number of readers or one exclusive writer per overlapping storage region. No move or destruction while borrowed. A borrow lasts through its last possible use along each control-flow path. Analyze branches, loops, early returns, captures, and deferred work. Reject reads after a possible move until all incoming paths restore initialization.

```parmanu
fn first(List<User> users) -> Optional<&User> {
    users.first()
}

let found = first(users)
users.append(User("Lin", 30))  // Error if found is used below.
if let user = found { user.display() }
```

Returned views borrow from the receiver or the single eligible input. When ambiguous, declare the source, as in `fn choose(User a, User b) -> &User from a`. Verify that every returned borrow originates there. Reject escaping locals, temporary owners, and unsupported lifetime relationships. A collection of views carries the same restrictions.

The native compiler supports [free functions](../examples/references.pr) and [read-only methods](../examples/receivers.pr) with non-generic block bodies. Return a matching concrete object parameter or `self` directly, with or without `return`. If more than one source matches, specify `from self` or name the parameter with `from`. Overrides must preserve the source by receiver or parameter position.

For an [exclusive view](../examples/exclusive.pr), write `fn edit(inout Counter c) -> &mut Counter { c }` or return `self` from a `mut fn`. An exclusive result requires a matching `inout` parameter or mutable receiver. The native compiler currently requires method and result mutability to match.

Use a named receiver or positional source argument and bind the result directly with `let`. In `let x = edit(&c)`, the binding is fixed and `x.step()` can mutate the counter. Reading or writing `c` is forbidden until the last use of `x` and any views derived from it. A shared view of `x` temporarily prevents mutation through `x`. Checked errors on these functions and more complex return bodies remain planned.

### Returning an owned field by reference

Name the owner with `from` when the returned view points into a different type. The [field returns example](../examples/field_returns.pr) lends the same nested item for reading and editing.

```parmanu
fn contents(Parcel p) -> &Item from p { return p.box.item }
fn change(inout Parcel p) -> &mut Item from p { p.box.item }
```

A method can use `from self`. The compiler checks each field's visibility, the declared source, the final concrete type and whether exclusive access is available. A `take` parameter cannot supply a returned view. The caller borrows the entire source until the view's last use, even if the function selected just one field. This also protects calls dispatched through an override.

### Conditional branches

The native compiler checks the arms of ordinary `if` and `else if` chains separately, including nested conditionals. A write in one arm can proceed when only the sibling arm uses the reference. Within an arm, the owner becomes writable after the final read if the reference is also unused on the remaining path.

```parmanu
fn choose(bool increment) -> int {
	n := 2
	let view = &n
	if increment {
		n++
	} else {
		assert(view == 2)
		n += 2
	}
	n
}
```

Adding `io.println(view)` after the conditional would keep the borrow live through both writes. A deferred read also keeps it live. The [branch examples](../examples/branch_loans.pr) include exclusive field access and nested slices.

An arm that returns directly can mutate the owner before returning even if the fallthrough path reads the reference. In the example's `early` function, only the inner returning arm increments `n`. An inner return alone does not end the outer path. The checker remains conservative across loops, switch expressions and deferred work.

### Arrays and slices

Iterating directly over an array borrows it for reading until the loop ends. Code that previously assigned to the array inside its own loop must move those writes after the loop or iterate over an integer range and index the array explicitly.

The [views example](../examples/views.pr) shows how the native checker releases a slice after its last use. A live subslice keeps its parent and the original array borrowed, even when the parent is never named again. All slices currently borrow the whole array. The checker conservatively retains earlier views across deferred work until scope exit.

### Range bounds

A bound such as `limit` in `0..limit` counts as a use of the binding. In the [borrowing example](../examples/borrowing.pr), the owner can change after the loop. Moving the increment before the loop would conflict with the shared reference. The native checker treats the entire loop as one statement for outer loans.

### Owned object fields

Classes and structs can store an earlier concrete class or struct from the same package. The [owned fields example](../examples/owned_fields.pr) uses nested records, a primary constructor and an explicit initializer. Pass a fresh object directly or transfer a named local with `move`. Borrow a field with `let item = &box.item` or `let item = &mut box.item`. Bind intermediate views to reach deeper fields.

An inline field contains the complete storage of its child. Returning a record preserves those children without retaining pointers to the callee's frame. The native frame limit includes this storage and constructor temporaries. Recursive inline layouts, interface fields and implicit copies of owned fields are rejected.

### Recursive boxed fields

Use `Optional<Box<Node>> next` inside `Node` to terminate a chain with `None` or own another node with `Some(Box<Node>(move tail))`. A fresh constructor can replace `move tail`. The [recursive example](../examples/boxed.pr) traverses a chain and demonstrates cleanup when a later constructor argument fails.

Use `if let child = &node.next { ... }` for read-only access. The child cannot be moved out or mutated through this view. The owner stays borrowed while the view is live. A present field destroys its payload before freeing its allocation. Destruction uses native stack space proportional to nesting depth.

The native compiler supports this form only in fields with a concrete payload type already declared or currently being defined. Replacing a boxed field directly and creating cycles are outside this subset.

### Local heap ownership

Use `let item = Box<Item>(Item(7))` for an immutable local or `item := Box<Item>(Item(7))` for a mutable local. Access fields and borrow the payload like an ordinary object. As the [heap example](../examples/heap.pr) shows, `move item` transfers the payload into independent storage. Scope exit releases the allocation even after extraction. The compiler infers these bindings for concrete objects. Explicit box types in signatures remain unsupported.

### Partial moves

Use `move order.first` to transfer an owned object field into a new binding or a `take` argument. Other fields remain usable, including through existing disjoint views. A loan of the field itself or of the whole owner prevents the move. A moved field cannot be accessed again until it has been initialized with a value of the same type.

```parmanu
order := Order(Item(10), Item(20), 7)
let saved = move order.first
io.println(order.id)
order.first = Item(30)
io.println(saved.value)
```

The [complete example](../examples/partial_moves.pr) moves two fields and restores them independently. The last line above prints `10`. The replacement has independent storage. A mutable owner can restore missing fields. Whole-object operations, including method calls and passing the owner to another function, require all fields to be present.

The native subset supports direct fields on named local owners. Extract a nested record first to move one of its children. Moves through borrowed views and moves of owners used by pending deferred work are rejected. Scalar fields copy normally. Use `&mut` to edit a live child in place.

### Conditional moves

Each ordinary `if` arm starts with the ownership state that followed evaluation of its condition. After the conditional, a field is available only when it is present on every path that reaches that point. A missing `else` contributes an unchanged path. A returning arm does not constrain later code. The same rule applies to consuming the entire owner.

The [conditional moves example](../examples/conditional_moves.pr) moves different fields in different arms. Assigning fresh values to both potentially missing fields makes the whole object available again. A single replacement is insufficient if the other field may still be missing. Moves in repeated conditions and loop steps remain restricted.

### Switch ownership

Scalar, enum and optional switches check each arm from the state after the input expression. The [switch example](../examples/switch_moves.pr) consumes one item in either of two exclusive arms. It also restores a missing field on every path that reaches the next statement. A scalar switch without a default includes the possibility that no arm runs.

Case labels cannot consume owners. A binding inside a `Some` pattern is a view of the payload. Moving that binding would invalidate the original optional and is rejected.

### Loop ownership

Every path that reaches the next iteration must leave each previously initialized owner and field available. Replace a moved field before `continue` or before falling through the loop body. Locals constructed inside the loop are fresh on each pass. A `break` may consume an outer value, but code after the loop must account for that exit as well as the possibility of zero iterations.

The [loop example](../examples/loop_moves.pr) covers range, counted and condition loops. Repeated tests and step expressions cannot consume an owner.

### Local field references

The [field borrowing example](../examples/fields.pr) uses `let x = &mut p.x` and `let y = &mut p.y` together. Each exclusive view blocks direct access to its field and calls that read or mutate the whole object. A shared view such as `let a = &p.x` allows other readers. Both forms prevent moving the owner while the view is live. Field visibility still applies. The native compiler supports scalar and owned object fields on named objects, including `self`.

## Destruction and concurrency

### Native destructor syntax and migration

The [destruction example](../examples/destruction.pr) shows the order of cleanup on successful and failing paths.

A class or struct can declare a private `fn deinit()` with a block body, no arguments, no result and no checked errors. This reserves the method name `deinit` for automatic cleanup. Rename an existing ordinary method of that name and update its callers before rebuilding. Explicit calls, virtual overrides and public destructors are rejected. The compiler invokes the most derived destructor first, then that type's fields in reverse declaration order, then the base.

Bind resources to named owners, return them directly or transfer them into an owning field. For a consuming call use a final `take` parameter of the exact resource type. An object with a custom destructor must remain intact until destruction, so it cannot be partially moved. Other containers can transfer a field independently. Optional resource values, discarded resource temporaries and implicit resource copies are unsupported.

### Temporary arguments

A positional read-only object parameter can borrow a constructor or a function result directly. In the [temporary argument example](../examples/temporaries.pr), `sum(File(1), open(2))` releases the second temporary first, then the first, before using the sum. If evaluation fails, only initialized arguments are destroyed. A function that returns a reference must receive a named owner for its declared source.

Destroy initialized owners exactly once in reverse creation order on normal and checked-error exits. Moved-out storage is skipped. Destroy derived state before base state. Use `defer` for scope-exit work and `errdefer` for checked-error exits. Register cleanup in execution order and run it in reverse, interleaved with owner destruction. Panic termination does not guarantee cleanup.

### Shared local ownership

Create a read-only owner with `let first = Rc<Item>(Item(9))`. Use `let second = Rc<Item>(share first)` to acquire another owner of the same concrete type. The [sharing example](../examples/shared.pr) releases aliases at loop exits and runs the destructor once when the last owner leaves scope. Moving out, mutating and sharing a plain borrow are rejected.

### Shared fields

An `Rc<Item>` field holds one strong reference. Initialize it with `Rc<Item>(Item(1))` or `Rc<Item>(share existing)`. Acquire an independent read-only owner with `let item = Rc<Item>(share pair.left)`. The [shared fields example](../examples/shared_fields.pr) shows how aliases survive a return and unwind after a failed constructor. Raw field copies and moving a payload out of a shared field are rejected.

### Weak references

Use `let weak = Weak<Item>(share owner)` with an existing `Rc<Item>` local or field. A weak reference keeps the allocation available for checking the count, without extending the payload's lifetime. When the last strong owner leaves scope, the payload is destroyed. The last weak reference releases the remaining storage.

Use `if let value = &weak` or `if let value = &watch.item` to acquire a read-only strong owner for the successful arm. An expired reference takes the absent branch. The [weak reference example](../examples/weak.pr) covers both outcomes.

### Atomic shared ownership

Use `let owner = Arc<Item>(Item(7))` and `let alias = Arc<Item>(share owner)` for read-only ownership with an atomic strong count. The [atomic ownership example](../examples/atomic.pr) also constructs a field and acquires an alias from it. An Arc can share only with another Arc of the same concrete type.

The final strong decrement destroys the payload. The allocation remains until the last weak reference is released. The compiler emits locked operations on x64 and an acquire/release exclusive loop on ARM64. Atomic counts alone do not make a payload safe to transfer between threads. Scoped workers can read a restricted set of Arc payloads.

### Atomic weak references

Use `let weak = Weak<Arc<Item>>(share owner)` with an Arc local or field. In `if let item = &weak`, the compiler acquires a strong Arc only if the count is still positive. An upgrade that loses a race with the last release takes the absent branch. The [atomic weak example](../examples/atomic_weak.pr) shows upgrades from locals and fields. The nested type distinguishes atomic owners from `Weak<Item>`, which still requires an Rc.

### Scoped native tasks

The [task example](../examples/tasks.pr) uses `scope { spawn double(&left) spawn double(&right) }` to run two workers on distinct integers. Each spawn starts an OS thread. The enclosing block joins the worker before releasing its borrowed storage. Use a shorter `scope` block to resume access earlier. Cleanup runs in reverse registration order, including on return, loop jumps and checked errors.

### Task arguments

A worker is a same-package, non-generic procedure with a block body. The [task arguments example](../examples/task_args.pr) combines positional inputs and multiple outputs. Pass `int`, `bool`, `char` and `f64` expressions by value, or pass distinct mutable locals with `&` for matching `inout` parameters. Arguments are evaluated left to right. If evaluation throws, the worker never starts.

Each exclusive loan begins when its argument is evaluated. The parent cannot read, write or lend that local until the join. A view with a later use prevents spawning. Parameters, fields, references, objects and shared owners cannot be borrowed exclusively by a task.

Workers can use local scalar computation, control flow, verified helpers and operations on channel parameters. They cannot return a value or throw checked errors. Runtime traps terminate the process. Workers remain scoped. Cancellation is cooperative through channels.

### Worker helper calls

The [helper example](../examples/task_helpers.pr) calls a chain of arithmetic functions before sending a result. A helper must be a non-generic function with a block body. Each parameter is a scalar input or scalar `inout` loan, and the result is a scalar or absent. The allowed scalars are `int`, `bool`, `char` and `f64`.

The compiler checks each reachable body, including branches that might never run. It rejects recursive call cycles, string literals, I/O, deferred work other than channel shutdown, nested spawns and checked errors. Grouping parentheses are supported after `=`, `(`, `,` and the arithmetic operators `+`, `-`, `*`, `/`.

The [worker method example](../examples/worker_methods.pr) updates a moved counter and calls a virtual reader. Methods use the same scalar parameter and result rules as helpers. A shared receiver permits read-only calls. For virtual calls the compiler checks every implementation in the dispatch table. Even an override that never runs can prevent compilation if it performs I/O.

### Sharing with workers

Use `spawn multiply(share factor, &value, 1)` to lend the payload of an `Arc<Factor>` local or field to a read-only `Factor` parameter. The type must match exactly and have only `int`, `bool`, `char` or `f64` leaf fields. Plain objects and Rc owners are rejected. Multiple tasks may share the same owner.

The [shared worker example](../examples/task_shared.pr) shows two concurrent readers. The parent retains a strong reference during argument evaluation and releases it after the join. If another argument fails, cleanup releases the pending reference without attempting a join.

### Moving into workers

A worker can consume an object through a `take Job` parameter. Write `spawn compute(move job, &result)` to transfer a local or `move batch.first` to transfer an owned field. A moved field can be initialized again while the worker uses its independent storage. See the [worker move example](../examples/task_move.pr).

The concrete type must match exactly and contain only transferable scalar leaves. Existing restrictions on partial moves, live borrows, repeated loop paths and deferred uses apply across the `scope` boundary. A move remains effective after the join.

### Nested worker payloads

A record may contain inline classes and structs. The compiler checks every field recursively. The [nested worker example](../examples/nested_workers.pr) moves one job into a worker and lends a second job through an Arc. The moved job can be edited privately. The shared job permits only read-only views, including views of its children. Text and non-atomic reference-counted fields are rejected at any depth.

### Atomic fields in workers

The [nested Arc example](../examples/worker_arc.pr) shares a record with one reader and moves two records to other workers. All three retain the same child through `let item = Arc<Item>(share leaf.value)`. Workers may acquire aliases of existing atomic owners. Creating a fresh payload in a worker remains unsupported. If a moved field can release the final strong reference, the compiler checks the child destructor and its helpers for worker safety.

The [weak worker example](../examples/worker_weak.pr) reads a `Weak<Arc<Item>>` field using `if let item = &watch.item`. The atomic upgrade succeeds only while a strong owner remains. The worker holds that owner through the successful branch. Even a shared watch requires a worker-safe target destructor because the upgraded reference could become the last strong owner. Ordinary `Weak<Item>` fields refer to single-threaded Rc values and cannot cross this boundary.

### Boxed worker payloads

The [boxed worker example](../examples/boxed_workers.pr) moves a list with an `Optional<Box<Node>>` link and reads another through an Arc. The compiler follows boxed edges when checking field types, including recursive links. The worker frees its boxes on exit. For a shared graph the parent retains ownership through the join.

The [worker cleanup example](../examples/worker_cleanup.pr) moves a job whose boxed child defines `deinit`. Destructors on moved records, base classes and nested fields must obey the same restrictions as the worker, including every helper they call. Calling `io.println` from one of these destructors is a compile-time error. Shared Arc payloads still run cleanup in the parent.

The [pending moves example](../examples/pending_moves.pr) passes two owned records with an output loan between them. Arguments are evaluated from left to right. If a later argument propagates a checked error, the parent destroys pending moves in reverse order without starting a worker. A successful launch transfers cleanup responsibility to the worker.

### Integer channels

Use `let inbox = Channel<int>()` to create an empty queue of capacity one in the current stack frame. Pass its name to a `Channel<int>` parameter in a normal call or a scoped worker. Handles cannot be copied into another binding, returned, moved or passed by `inout`. All tasks using the channel join before the slot expires.

### Buffered channels

Pass a positive integer literal to choose the capacity, for example `Channel<int>(3)`. Successfully sent messages arrive in FIFO order. The `try_` operations return immediately on a full send or empty receive. Concurrent callers can retry if another operation holds the queue. The [buffered example](../examples/buffered.pr) reuses a slot after the queue fills.

The new layout uses four header words plus one word per message and one handle word. Existing `Channel<int>()` programs retain capacity one but use three more frame words per channel. If a function reaches the native frame limit, reduce capacity or split the work across functions. Rebuild the entire program with one compiler version.

The [channel example](../examples/channels.pr) sends a value from a worker. `inbox.try_send(value)` returns true if it stores the integer. `inbox.try_receive()` returns `Optional<int>` and removes a received integer. Zero is a valid message. Neither operation waits for another task. An empty receive, a full send or a busy queue reports absence or failure. The queue uses atomic reservation and release, with no fairness guarantee.

### Blocking operations and closure

Use `queue.send(value)` to wait for space and `queue.receive()` to wait for a value. A successful send returns true. A receive returns `Optional<T>`. When the queue cannot make progress, the OS parks the calling thread. Other threads can continue to use the queue.

Calling `queue.close()` more than once is safe. Closure wakes waiters and prevents further sends. Both send operations return false on a closed queue. Receivers can drain buffered values in FIFO order. Once the closed queue is empty, both receive operations return `None`.

The [blocking example](../examples/blocking.pr) shows how to register `defer queue.close()` after spawning workers. Cleanup runs in reverse order, so the channel closes before the parent joins them. Without a producer or a close, a blocking receive may wait forever. A blocked sender likewise needs a reader or a close.

### Deferred worker shutdown

A producer can register `defer queue.close()` at the start of its body. The queue then closes automatically on a normal exit or early return. Use `defer queue.cancel()` to discard pending messages instead. The [worker shutdown example](../examples/task_shutdown.pr) covers both paths.

Designate one closer. If several producers share a queue, the first one to close it stops all other sends. A parent can join the producers in a nested scope and then close their queue. A channel stays open until code explicitly closes or cancels it, including through deferred cleanup.

### Cooperative cancellation

Use `queue.cancel()` to discard unread messages, prevent further sends and wake waiting readers and writers. Receivers get `None` and senders get false. `queue.cancelled()` distinguishes cancellation from normal closure. Cancellation is permanent, including after another close or cancel. A value already received belongs to the receiver.

The [cancellation example](../examples/cancellation.pr) registers `errdefer queue.cancel()` after spawning listeners. Cancellation affects that channel only. It does not interrupt unrelated work or forcibly stop a thread. A worker doing a long computation can check `queue.cancelled()` between steps.

### Channel payload types

Choose `Channel<int>`, `Channel<bool>` or `Channel<char>`. A send requires the exact element type, and receiving from `Channel<T>` produces `Optional<T>`. Capacity is independent of the element type. An ordinary function or scoped worker must declare the same channel type as the caller. The [typed channels example](../examples/typed_channels.pr) transfers Unicode scalar values and distinguishes a received `false` from an empty queue.

### Iterating over a channel

Use `for value in queue` to wait for successive messages. Each iteration consumes one item and binds it immutably. The loop ends when the queue is closed and drained, or when it is cancelled. Breaking the loop leaves the remaining messages available. The [iteration example](../examples/channel_loop.pr) covers zero, false, early exit and cancellation.

### A fixed worker pool

The [worker pool example](../examples/worker_pool.pr) starts three native workers once per batch. They compete for messages from one channel and accumulate separate counts and sums. The parent reads their totals after all three joins. No thread is created per message.

The parent registers `defer jobs.close()` after starting the workers, so the queue closes before the joins. Producers wait when the buffer fills. Workers sleep when it is empty and exit once the closed queue drains. Every integer remains available for data. This is a fixed group of native threads without a runtime scheduler.
