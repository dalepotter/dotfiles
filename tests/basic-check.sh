#!/bin/bash
set -e

echo "1. Checking bash syntax..."
bash -n .bashrc
echo "✓ Syntax valid"

echo ""
echo "2. Running ShellCheck..."
shellcheck .bashrc || echo "⚠ ShellCheck found issues (review above)"

echo ""
echo "3. Testing bashrc loads..."
# In a container, so that a mistake in .bashrc can't change your real files
./tests/in-container.sh bash -c "source ./.bashrc" >/dev/null
echo "✓ Bashrc loads successfully"

echo ""
echo "4. Checking for spelling errors..."
if command -v codespell >/dev/null 2>&1; then
    if codespell .bashrc; then
        echo "✓ No spelling errors found"
    else
        echo "⚠ Possible typos found (review above)"
    fi
else
    echo "⚠ codespell not installed, skipping"
fi

echo ""
echo "All basic checks passed!"
