#! /bin/bash

#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#
# PURPOSE:       Test suite for testing the data detection, special characters, invalid arguments and the commit.
# TITLE:         Setup robustness tests
# AUTHOR:        @Josee9988 | Jose Gracia
# VERSION:       See in ./../CHANGELOG.md
# NOTES:         This script is called by the TESTS_RUNNER.sh script. Every test uses its own temporary git repository.
# BASH_VERSION:  5.1.4(1)-release (x86_64-pc-linux-gnu)
# LICENSE:       see in ../LICENSE (project root) or https://github.com/Josee9988/project-template/blob/master/LICENSE
# GITHUB:        https://github.com/Josee9988/
# REPOSITORY:    https://github.com/Josee9988/project-template
# ISSUES:        https://github.com/Josee9988/project-template/issues
# MAIL:          jgracia9988@gmail.com
#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#~#

TESTS_TRASH_DIR="tests/.ignore.tests_trash"
PROJECT_ROOT="$PWD"
TEST_REPOSITORY="$PROJECT_ROOT/$TESTS_TRASH_DIR/repository"
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE # make sure that the real repository is never used

setUp() {
    mkdir -p "$TEST_REPOSITORY/tests"
    cp -R .github .gitignore bin CHANGELOG.md LICENSE README.md SETUP_TEMPLATE.sh "$TEST_REPOSITORY"
    cd "$TEST_REPOSITORY" || exit
    echo "placeholder" >tests/placeholder.txt # the real tests are not copied, to avoid running them recursively
    git init -q . || exit 1 # without its own repository, the next commands would modify the real one
    git config user.name "FAKE_NAME"
    git config user.email "fake@example.com"
    git config commit.gpgsign false
    git config core.hooksPath /dev/null
    git remote add origin "https://github.com/fake-user/my-cool-app.git"
    git add . && git commit -q -m "initial commit"
}

tearDown() {
    cd "$PROJECT_ROOT" || exit
    rm -rf "${TEST_REPOSITORY:?}"
}

# TESTS
suite() {
    suite_addTest testRemoteUrlDetection
    suite_addTest testHttpsRemoteIsUsed
    suite_addTest testMissingDataStopsTheScript
    suite_addTest testUnknownOptionStopsTheScript
    suite_addTest testCommitIncludesScriptRemoval
    suite_addTest testReadmeLinks
    suite_addTest testSpecialCharacters
}

assertRemoteUrl() { # url expected_username expected_project_name
    parseRemoteUrl "$1"
    assertEquals " wrong username for '$1'" "$2" "$NEW_USERNAME"
    assertEquals " wrong project name for '$1'" "$3" "$PROJECT_NAME"
}

testRemoteUrlDetection() {
    # shellcheck source=bin/FUNCTION_HELPERS.sh disable=SC1091
    source bin/FUNCTION_HELPERS.sh
    assertRemoteUrl "git@github.com:foo/my-app.git" "foo" "my-app"
    assertRemoteUrl "https://github.com/foo/my-app.git" "foo" "my-app"
    assertRemoteUrl "https://github.com/foo/my-app" "foo" "my-app"
    assertRemoteUrl "https://github.com/foo/my-app/" "foo" "my-app"
    assertRemoteUrl "https://token@github.com/foo/my-app.git" "foo" "my-app"
    assertRemoteUrl "ssh://git@github.com/foo/my-app.git" "foo" "my-app"
    assertRemoteUrl "git@github.com:foo/site.js.git" "foo" "site.js"
    assertRemoteUrl "origin" "" "" # what git returns when there is no remote
}

testHttpsRemoteIsUsed() {
    bash SETUP_TEMPLATE.sh --type=web --omit-verification --omit-commit >/dev/null 2>&1
    assertTrue " the setup failed" $?
    assertTrue " wrong README.md title" "grep -qF 'fake-user/my-cool-app' README.md"
    assertTrue " wrong CODEOWNERS" "grep -qF '@fake-user' .github/CODEOWNERS"
    assertEquals " backup files were left" "" "$(find . -name '*.setup_template_backup')"
}

testMissingDataStopsTheScript() {
    git remote remove origin
    bash SETUP_TEMPLATE.sh --type=web --omit-verification --omit-commit >/dev/null 2>&1
    assertFalse " the script should fail" $?
    assertEquals " files were modified" "" "$(git status --porcelain)"
}

testUnknownOptionStopsTheScript() {
    bash SETUP_TEMPLATE.sh --type=web --omit-verification --omit-comit >/dev/null 2>&1
    assertFalse " the script should fail" $?
    assertEquals " files were modified" "" "$(git status --porcelain)"
    assertEquals " a commit was made" "1" "$(git rev-list --count HEAD)"
}

testCommitIncludesScriptRemoval() {
    bash SETUP_TEMPLATE.sh --type=web --omit-verification >/dev/null 2>&1
    assertEquals " the commit was not made" "2" "$(git rev-list --count HEAD)"
    assertEquals " there are uncommitted changes" "" "$(git status --porcelain)"
    assertEquals " the script is still in the repository" "" "$(git ls-files SETUP_TEMPLATE.sh)"
}

testReadmeLinks() {
    bash SETUP_TEMPLATE.sh --type=web --omit-verification --omit-commit >/dev/null 2>&1
    assertFalse " the project name lost its dashes" "grep -q 'my cool' README.md"
    assertTrue " wrong sponsor badge" "grep -qF 'badge/Sponsor-fake--user/my--cool--app-blue' README.md"
    assertFalse " there is a visible link to the removed LICENSE" "grep -q '^See the license' README.md"
}

testSpecialCharacters() {
    # shellcheck disable=SC2016
    bash SETUP_TEMPLATE.sh --username='a/b&c\d' --type='$(touch INJECTED) `touch INJECTED`' --omit-verification --omit-commit >/dev/null 2>&1
    assertTrue " the setup failed" $?
    assertFalse " the project type was executed" "[ -e INJECTED ]"
    assertTrue " wrong CODEOWNERS" "grep -qF '@a/b&c\\d' .github/CODEOWNERS"
    assertTrue " the project type was modified" "grep -qF '(touch INJECTED)' CHANGELOG.md"
}

# Load and run shUnit2.
. tests/shunit2
