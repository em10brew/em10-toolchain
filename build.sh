#!/bin/sh
# build.sh PREFIX: binutils 2.45 and GCC 14.3.0 (C only) for mn10300-elf,
# installed into PREFIX. Downloads into ./src, builds in ./work.
# Needs gcc, g++, make, bison, flex, texinfo, curl, bzip2 and xz.
set -eu
prefix=${1:?usage: build.sh PREFIX}
case $prefix in /*) ;; *) prefix=$PWD/$prefix ;; esac
cd "$(dirname "$0")"
top=$PWD
jobs=$(nproc)
gnu=https://ftp.gnu.org/gnu

mkdir -p src work "$prefix"
get() {
	[ -f "src/${1##*/}" ] || curl -fsSL --retry 5 -o "src/${1##*/}" "$1"
}
get $gnu/binutils/binutils-2.45.tar.xz
get $gnu/gcc/gcc-14.3.0/gcc-14.3.0.tar.xz
get $gnu/gmp/gmp-6.2.1.tar.bz2
get $gnu/mpfr/mpfr-4.1.0.tar.bz2
get $gnu/mpc/mpc-1.2.1.tar.gz
sha256sum -c SHA256SUMS

# GMP 6.2.1 does not configure with a compiler that defaults to C23
export CC="${CC:-gcc -std=gnu17}" CXX="${CXX:-g++ -std=gnu++17}"
cd work
[ -d binutils-2.45 ] || tar xf "$top/src/binutils-2.45.tar.xz"
[ -d gcc-14.3.0 ] || tar xf "$top/src/gcc-14.3.0.tar.xz"
# GCC builds these three itself when it finds them in its own tree
for p in gmp-6.2.1.tar.bz2 mpfr-4.1.0.tar.bz2 mpc-1.2.1.tar.gz; do
	d=gcc-14.3.0/${p%%-*}
	[ -d "$d" ] || { mkdir "$d"; tar xf "$top/src/$p" -C "$d" --strip-components=1; }
done

mkdir -p build-binutils build-gcc
cd build-binutils
../binutils-2.45/configure --target=mn10300-elf --prefix="$prefix" \
	--disable-nls --disable-werror --disable-gdb --disable-sim --disable-gprofng
make -j"$jobs"
make install-strip

cd ../build-gcc
PATH=$prefix/bin:$PATH
../gcc-14.3.0/configure --target=mn10300-elf --prefix="$prefix" \
	--enable-languages=c --disable-nls --disable-werror --without-headers --with-newlib \
	--disable-libssp --disable-libquadmath --disable-shared --disable-threads \
	--disable-multilib --disable-bootstrap --without-isl --without-zstd
make -j"$jobs" all-gcc all-target-libgcc
make install-strip-gcc install-target-libgcc
"$prefix/bin/mn10300-elf-gcc" --version
