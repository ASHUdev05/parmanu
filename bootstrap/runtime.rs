#[allow(dead_code)]
mod rt {
    use std::cell::RefCell;
    use std::io::Write;

    thread_local! {
        static WORDS: RefCell<Vec<i64>> = RefCell::new(vec![0; 1 << 21]);
    }

    // Recovery builds use binary streams. Packaged cross-compilers also accept paths.
    #[cfg(not(parmanu_host))]
    pub fn command() -> i64 {
        0
    }

    #[cfg(parmanu_host)]
    pub fn command() -> i64 {
        let args: Vec<_> = std::env::args_os().skip(1).collect();
        match args.as_slice() {
            [] => 0,
            [cmd] if cmd == "version" => 3,
            [cmd, _] if cmd == "check" => 2,
            [cmd, _, flag, _] if flag == "-o" && cmd == "build" => 1,
            [cmd, _, flag, _] if flag == "-o" && cmd == "test" => 5,
            _ => 4,
        }
    }

    pub fn load(index: i64) -> i64 {
        WORDS.with_borrow(|words| words[index as usize])
    }

    pub fn store(index: i64, value: i64) {
        WORDS.with_borrow_mut(|words| words[index as usize] = value);
    }

    pub fn flush(count: i64) {
        WORDS.with_borrow(|words| {
            let bytes: Vec<_> = words[..count as usize].iter().map(|&v| v as u8).collect();
            #[cfg(parmanu_host)]
            if let Some(path) = std::env::args_os().nth(4) {
                std::fs::write(path, bytes).unwrap_or_else(|e| fail(0, &e.to_string()));
                return;
            }
            io::stdout()
                .write_all(&bytes)
                .unwrap_or_else(|e| fail(0, &e.to_string()));
        });
    }
    use std::io::{self, Read};
    use std::sync::OnceLock;

    pub fn read() -> &'static str {
        static SOURCE: OnceLock<String> = OnceLock::new();
        SOURCE.get_or_init(|| {
            #[cfg(parmanu_host)]
            if let Some(path) = std::env::args_os().nth(2) {
                return std::fs::read_to_string(path).unwrap_or_else(|e| fail(0, &e.to_string()));
            }
            let mut source = String::new();
            io::stdin()
                .read_to_string(&mut source)
                .unwrap_or_else(|e| fail(0, &e.to_string()));
            source
        })
    }

    pub fn byte(s: &str, offset: i64) -> i64 {
        s.as_bytes()
            .get(offset as usize)
            .map_or(-1, |v| i64::from(*v))
    }

    pub fn slice(s: &'static str, start: i64, end: i64) -> &'static str {
        s.get(start as usize..end as usize)
            .unwrap_or_else(|| fail(start, "invalid UTF-8 range"))
    }

    pub fn print(value: impl std::fmt::Display) {
        print!("{value}");
    }

    pub fn println(value: impl std::fmt::Display) {
        println!("{value}");
    }

    pub fn fail(offset: i64, message: &str) -> ! {
        eprintln!("error at byte {offset}: {message}");
        std::process::exit(1)
    }
}
