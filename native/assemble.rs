#![no_std]
#[cfg(not(linux_runtime))]
core::arch::global_asm!(include_str!("runtime.s"));
#[cfg(linux_runtime)]
core::arch::global_asm!(
    ".set LINUX, 1",
    include_str!("runtime.s"),
    include_str!("linux.s")
);
