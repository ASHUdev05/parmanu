#![no_std]
#[cfg(templates)]
core::arch::global_asm!(include_str!("templates-arm.s"));
#[cfg(not(templates))]
core::arch::global_asm!(include_str!("runtime-arm.s"));
