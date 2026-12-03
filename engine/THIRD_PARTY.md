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
