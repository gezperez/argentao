# Third-party code in engine/

## engine/src/dice.cpp, engine/include/engine/dice.h

A port, not a copy, of two works; the arithmetic must match them bit for bit.

**Godot Engine, `core/math/random_pcg.h` and `random_pcg.cpp`** (tag 4.7.2-stable,
https://github.com/godotengine/godot), MIT license:

> Copyright (c) 2014-present Godot Engine contributors (see AUTHORS.md).
> Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.
>
> Permission is hereby granted, free of charge, to any person obtaining
> a copy of this software and associated documentation files (the
> "Software"), to deal in the Software without restriction, including
> without limitation the rights to use, copy, modify, merge, publish,
> distribute, sublicense, and/or sell copies of the Software, and to
> permit persons to whom the Software is furnished to do so, subject to
> the following conditions:
>
> The above copyright notice and this permission notice shall be
> included in all copies or substantial portions of the Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
> EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
> MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.
> IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY
> CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT,
> TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE
> SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

**PCG32** (the generator under RandomPCG), by Melissa E. O'Neill,
https://www.pcg-random.org, https://github.com/imneme/pcg-c-basic,
Apache License 2.0 (https://www.apache.org/licenses/LICENSE-2.0).
Copyright 2014 Melissa O'Neill. The seeding, `pcg32_random_r` and
`pcg32_boundedrand_r` steps in `dice.cpp` follow her minimal C implementation
(as Godot ships it in `thirdparty/misc/pcg.h`).

## native/ (godot-cpp)

`native/` is built against godot-cpp (MIT, https://github.com/godotengine/godot-cpp,
commit 327ba4aadfd28837d46d7524e8e69283b9af0c62). It is fetched by
`tools/build_native.sh` and is git-ignored: none of its code is committed here.

## native/third_party/argon2/ (Argon2)

The Argon2 reference implementation (C), tag 20190702 of
https://github.com/P-H-C/phc-winner-argon2 (zip from codeload.github.com,
1.5 MB; SHA-256 of the zip
`506a80b90ac3ca8407636f3b26b7fed87a55f2f1275cde850cd6698903c4f008`), by
Daniel Dinu, Dmitry Khovratovich, Jean-Philippe Aumasson and Samuel Neves.
Licence: **CC0 1.0 or Apache License 2.0, at our option** (the full text is
in `native/third_party/argon2/LICENSE`; we use it under CC0). Only what the
build needs is kept, unchanged: `include/argon2.h`; `src/argon2.c`,
`core.c`, `encoding.c`, `ref.c`, `thread.c` and their headers; `src/blake2/`
(`blake2b.c`, `blake2.h`, `blake2-impl.h`, `blamka-round-ref.h`). Built into
the extension by `native/SConstruct`; used only through
`native/src/argentao_password.cpp` (the server's password hashing,
`docs/SERVER.md` section 15).
