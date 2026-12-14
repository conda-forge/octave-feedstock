#!/bin/bash

set -ex

export CPPFLAGS="-I${PREFIX}/include ${CPPFLAGS}"

chmod +x configure
chmod +x build-aux/mk-opts.pl

if [[ $target_platform == "linux-ppc64le" || $target_platform == "osx-arm64" || $target_platform == "linux-aarch64" ]]; then
    # Needs to be set for cross-compilation
    export ax_blas_integer_size=4
fi

if [[ $target_platform == "osx-arm64" ]]; then
    export PKG_CONFIG=${BUILD_PREFIX}/bin/pkg-config
fi

./configure --help
./configure --prefix=$PREFIX \
    --enable-readline \
    --without-pcre2 \
    --enable-shared \
    --with-blas="-lblas" \
    --with-lapack="-llapack" \
    --with-fltk \
    --enable-dl \
    --without-qrupdate \
    --with-qt=5 \
    --with-magick=GraphicsMagick++ \
    --without-framework-carbon \
    --with-hdf5-includedir=${PREFIX}/include \
    --with-hdf5-libdir=${PREFIX}/lib || { cat config.log; exit 1; }

if [[ "$target_platform" == "osx-arm64" ]]; then
    # The build-env Fortran compiler makes configure record
    #   -L${BUILD_PREFIX}/lib/gcc/<triplet>/<version> -lemutls_w -lheapt_w ...
    # in FLIBS. That directory only exists in the build env, so the FLIBS
    # value compiled into mkoctfile/octave-config (via
    # build-aux/subst-config-vals.sh) would point at a stale path and any
    # package linking with FLIBS would fail with
    # "ld: library not found for -lemutls_w".
    # Strip the build-env -L path and its compiler-rt libs: when linking
    # through the conda clang driver (mkoctfile's CXXLD) the driver adds
    # its own resource dir and compiler-rt automatically.
    sed -i.bak \
        -e "s|-L${BUILD_PREFIX}/lib/gcc/[^ '\"]*||g" \
        -e "s|-lemutls_w||g" \
        -e "s|-lheapt_w||g" \
        build-aux/subst-config-vals.sh
    rm -f build-aux/subst-config-vals.sh.bak
fi

make -j${CPU_COUNT}
make install

# Copy the [de]activate scripts to $PREFIX/etc/conda/[de]activate.d.
# This will allow them to be run on environment activation.
for CHANGE in "activate" "deactivate"
do
    mkdir -p "${PREFIX}/etc/conda/${CHANGE}.d"
    cp "${RECIPE_DIR}/scripts/${CHANGE}.sh" "${PREFIX}/etc/conda/${CHANGE}.d/${PKG_NAME}_${CHANGE}.sh"
done

