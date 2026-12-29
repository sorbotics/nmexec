#!/bin/bash

set -e

PY_INTERPRETER="${PY_INTERPRETER:-python3.11}"
PACKAGE=$(awk -F'"' '/^name = / { print $2; exit }' pyproject.toml)
VENV_PATH="/var/lib/nmexec/venv"
STAGING_DIR="debian-files/var/lib/nmexec"
MODELS_DIR="yoloModels"

# Fail the build when the models are Git LFS pointers (a checkout without `lfs: true`
# packs 130-byte text files instead of the weights; the model selector then shows the pointer text).
if grep -rlq "^version https://git-lfs.github.com/spec" "$MODELS_DIR"; then
    echo "ERROR: $MODELS_DIR contains Git LFS pointers; check out with lfs: true or run 'git lfs pull'" >&2
    exit 1
fi

rm -rf debian-files
rm -rf "$VENV_PATH"
rm -rf dist

mkdir -p "$STAGING_DIR"

"$PY_INTERPRETER" -m pip install build uv
"$PY_INTERPRETER" -m build --wheel

"$PY_INTERPRETER" -m venv "$VENV_PATH"
"$VENV_PATH/bin/python" -m pip install -U uv
"$VENV_PATH/bin/python" -m uv pip install -U dist/*.whl

tar -zcf "$STAGING_DIR/$PACKAGE.tar.gz" -C "$VENV_PATH" .
cp -a "$MODELS_DIR" "$STAGING_DIR/"

rm -rf "$VENV_PATH"
rm -rf dist

mk-build-deps -i -r debian/control
# debuild scrubs the environment: pass the interpreter on to debian/rules (Depends)
debuild --set-envvar=PY_INTERPRETER="$PY_INTERPRETER" -b -us -uc
mv ../*.deb .

exit 0
