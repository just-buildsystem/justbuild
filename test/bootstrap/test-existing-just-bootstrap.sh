#!/bin/sh
# Copyright 2022 Huawei Cloud Computing Technology Co., Ltd.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.


set -eu

# Set paths

export PATH=/bin:/usr/bin:$PATH

# Relative on purpose, to test that bootstrap.py resolves it.
readonly EXISTING_JUST=bin/tool-under-test
readonly LOCALBASE=`pwd`/LOCALBASE
readonly WRKSRC=`pwd`/srcs/just
readonly WRKDIR=${TMPDIR}/work-just-bootstrap
mkdir -p ${WRKDIR}
readonly TESTDIR=${TMPDIR}/work-test
mkdir -p ${TESTDIR}
readonly TEST_BUILD_ROOT=${TMPDIR}/.just
mkdir -p ${TEST_BUILD_ROOT}
readonly TEST_OUT_DIR=${TMPDIR}/work-test-out
mkdir -p ${TEST_OUT_DIR}

# Provide pkg-config under a different name, as cross toolchains do.

readonly TOOLS_DIR="${TMPDIR}/cross-tools"
readonly PKG_CONFIG="${TOOLS_DIR}/cross-pkg-config"
readonly PKG_CONFIG_LOG="${TMPDIR}/pkg-config.log"
mkdir -p "${TOOLS_DIR}"
cat > "${PKG_CONFIG}" <<EOF
#!/bin/sh
echo "\$@" >> "${PKG_CONFIG_LOG}"
exec pkg-config "\$@"
EOF
chmod +x "${PKG_CONFIG}"

# bootstrap command

env LOCALBASE=${LOCALBASE} \
    PACKAGE=YES \
    EXISTING_JUST=${EXISTING_JUST} \
    JUST_BUILD_CONF='{"TOOLCHAIN_CONFIG":{"FAMILY": "clang", "PKGCONFIG": {"pkg-config": "'"${PKG_CONFIG}"'"}}, "PKG_CONFIG_ARGS":["--define-prefix"]}' \
    python3 ${WRKSRC}/bin/bootstrap.py ${WRKSRC} ${WRKDIR} 2>&1

# Verify that no bootstrap binaries were built

test ! -e ${WRKDIR}/bootstrap-just
test ! -e ${WRKDIR}/src/out-boot

# Verify that the configured pkg-config was used

grep -e --cflags "${PKG_CONFIG_LOG}"
grep -e --libs "${PKG_CONFIG_LOG}"

# Do some sanity checks with the binary

JUST=${WRKDIR}/out/bin/just
echo Build finished. Obtained ${JUST}

echo
${JUST} -h
echo
${JUST} version
echo
touch ${TESTDIR}/ROOT
cat > ${TESTDIR}/TARGETS <<'EOF'
{ "hello world":
  { "type": "generic"
  , "cmds": ["echo Hello World > out.txt"]
  , "outs": ["out.txt"]
  }
, "":
  { "type": "generic"
  , "cmds": ["cat out.txt | tr a-z A-Z > final.txt"]
  , "outs": ["final.txt"]
  , "deps": ["hello world"]
  }
}
EOF

echo ${JUST} install -o ${TEST_OUT_DIR} --workspace-root ${TESTDIR} --local-build-root ${TEST_BUILD_ROOT} '' ''
${JUST} install -o ${TEST_OUT_DIR} --workspace-root ${TESTDIR} --local-build-root ${TEST_BUILD_ROOT} '' ''

grep HELLO ${TEST_OUT_DIR}/final.txt

echo OK
