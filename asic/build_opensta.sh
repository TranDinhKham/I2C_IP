#!/bin/bash
# ==============================================================================
# build_opensta.sh - Build OpenSTA (parallaxsw/OpenSTA) tren Windows bang MSYS2 UCRT64
#
# Chay trong bash cua MSYS2:
#   C:\msys64\usr\bin\env MSYSTEM=UCRT64 CHERE_INVOKING=1 C:\msys64\usr\bin\bash.exe -l asic/build_opensta.sh
# Can san: MSYS2 voi gcc, tcl, make, bison, flex cua UCRT64/MSYS; Python 3 (Windows); git.
# Khong dung pacman de cai them (tranh nang cap MSYS2): cmake, ninja, swig lay tu pip
# trong venv rieng; Eigen va CUDD build tu ma nguon. Ket qua: $ROOT/OpenSTA/build/sta.exe
#
# Bien moi truong (tuy chon):
#   ROOT    thu muc cai (mac dinh /d/I2C_IP/tools/opensta)
#   PYTHON  python.exe cua Windows de tao venv
#   GIT_DIR thu muc chua git.exe neu MSYS2 khong co git
# ==============================================================================
set -e
ROOT=${ROOT:-/d/I2C_IP/tools/opensta}
PYTHON=${PYTHON:-/c/Users/User/AppData/Local/Programs/Python/Python311/python.exe}
GIT_DIR=${GIT_DIR:-/d/Git/cmd}
mkdir -p $ROOT && cd $ROOT

# 1. cmake, ninja, swig tu pip (venv rieng, khong dung den MSYS2)
if [ ! -d venv ]; then
  $PYTHON -m venv venv
  ./venv/Scripts/python.exe -m pip install -q cmake ninja swig
fi
export PATH=$ROOT/venv/Scripts:/ucrt64/bin:/usr/bin:$GIT_DIR:$PATH

# 2. Eigen 3.4.0 (chi header): cai vao eigen_install de co Eigen3Config.cmake
if [ ! -d eigen_install ]; then
  [ -d eigen ] || { curl -sL -o eigen.tar.gz https://gitlab.com/libeigen/eigen/-/archive/3.4.0/eigen-3.4.0.tar.gz
                    tar xzf eigen.tar.gz && mv eigen-3.4.0 eigen; }
  cmake -S eigen -B eigen/build -G Ninja -DCMAKE_INSTALL_PREFIX=$ROOT/eigen_install -DBUILD_TESTING=OFF -DEIGEN_BUILD_DOC=OFF
  cmake --install eigen/build
fi

# 3. CUDD (thu vien BDD, OpenSTA bat buoc). Clone bang git lam lech thoi diem file
#    sinh san cua autotools -> touch theo thu tu de make khong doi chay lai automake.
if [ ! -f cudd_install/lib/libcudd.a ]; then
  [ -d cudd ] || git clone --depth 1 https://github.com/cuddorg/cudd.git
  cd cudd
  touch aclocal.m4; sleep 1; touch configure config.h.in; find . -name Makefile.in -exec touch {} \;
  ./configure --prefix=$ROOT/cudd_install CC=gcc CXX=g++
  make -j8 && make install
  cd ..
fi

# 4. FlexLexer.h: dat rieng (khong dua ca /usr/include cua MSYS vao trinh bien dich UCRT64)
mkdir -p flex_include && cp /usr/include/FlexLexer.h flex_include/

# 5. OpenSTA. Ban va: CMakeLists goi thang etc/TclEncode.tcl (Windows khong chay
#    duoc file .tcl theo shebang) -> goi qua tclsh.
[ -d OpenSTA ] || git clone --depth 1 https://github.com/parallaxsw/OpenSTA.git
cd OpenSTA
sed -i 's#^  COMMAND etc/TclEncode.tcl #  COMMAND tclsh etc/TclEncode.tcl #' CMakeLists.txt
mkdir -p build && cd build
cmake -G Ninja -DCMAKE_BUILD_TYPE=Release -DCUDD_DIR=$ROOT/cudd_install \
  -DEigen3_DIR=$ROOT/eigen_install/share/eigen3/cmake -DFLEX_INCLUDE_DIR=$ROOT/flex_include \
  -DCMAKE_CXX_COMPILER=g++ ..
ninja -j8
ls -la sta.exe
