We need a basic opam project skeleton

  $ cat > CHANGES.md << EOF
  > ## 0.1.0
  > 
  > - Some feature
  > EOF
  $ cat > whatever.opam << EOF
  > opam-version: "2.0"
  > homepage: "https://github.com/foo/whatever"
  > dev-repo: "git+https://github.com/foo/whatever.git"
  > bug-reports: "git+https://github.com/foo/whatever.git"
  > description: "whatever"
  > synopsis: "Whatever"
  > maintainer: "somebody"
  > authors: "somebody"
  > license: "WTFPL"
  > EOF
  $ touch README
  $ touch LICENSE
  $ cat > dune-project << EOF
  > (lang dune 2.4)
  > (name whatever)
  > EOF

We need to set up a git project for dune-release to work properly

  $ cat > .gitignore << EOF
  > _build
  > /dune
  > run.t
  > EOF
  $ git init > /dev/null 2>&1
  $ git config user.name "dune-release-test"
  $ git config user.email "pseudo@pseudo.invalid"
  $ git add CHANGES.md whatever.opam dune-project README LICENSE .gitignore
  $ git commit -m "Initial commit" --quiet

We create a release through the `dune-release` process.

  $ dune-release tag -y
  [-] Extracting tag from first entry in CHANGES.md
  [-] Using tag "0.1.0"
  [+] Tagged HEAD with version 0.1.0
  $ dune-release distrib > /dev/null
  $ dune-release opam pkg > /dev/null 2>&1

Create a stand-in for opam-repository (and it needs to use the `master` branch):

  $ mkdir upstream-repo
  $ cd upstream-repo
  $ git init --initial-branch master --quiet
  $ cat > repo << EOF
  > opam-version: "2.0"
  > EOF
  $ mkdir -p packages/whatever/whatever.0.0.1
  $ cat > packages/whatever/whatever.0.0.1/opam << EOF
  > opam-version: "2.0"
  > EOF
  $ git add *
  $ git commit -m "Initial commit" -q
  $ cd ..

Clone our opam repository to our local copy:

  $ git clone upstream-repo local-repo --quiet

Clone our opam repository to a repo that we will push to:

  $ git clone upstream-repo remote-repo --quiet

Attempt to submit the new release (without opening a PR, which requires GitHub):

  $ dune-release opam submit --local-repo $(pwd)/local-repo --remote-repo $(pwd)/remote-repo --opam-repo $(pwd)/upstream-repo --skip-pr
  [-] Submitting
  [-] Preparing pull request to $TESTCASE_ROOT/upstream-repo
  [-] Fetching $TESTCASE_ROOT/upstream-repo#master
  [-] Checking out a local release-whatever-0.1.0 branch
  [-] Pushing release-whatever-0.1.0 to $TESTCASE_ROOT/remote-repo

Create a worktree:

  $ git worktree add worktree --quiet
  $ cd worktree
  $ cat > CHANGES.md << EOF
  > ## 0.2.0
  > 
  > - Some feature developed from worktree
  > EOF
  $ git commit -a -m "Releas from worktree" -q

Start the release:

  $ dune-release tag -y
  [-] Extracting tag from first entry in CHANGES.md
  [-] Using tag "0.2.0"
  [+] Tagged HEAD with version 0.2.0

Dune-release does not recognize that the worktree is clean:

  $ dune-release distrib > /dev/null
  dune-release: [WARNING] The repo is dirty. Uncommitted changes to files
                          (including dune-project) will not be included in the
                          distribution archive.
  $ git status
  On branch worktree
  nothing to commit, working tree clean

  $ dune-release opam pkg > /dev/null 2>&1

Submit new release (all paths need .. since we're in a subfolder)

  $ dune-release opam submit --local-repo $(pwd)/../local-repo --remote-repo $(pwd)/../remote-repo --opam-repo $(pwd)/../upstream-repo --skip-pr
  [-] Submitting
  [-] Preparing pull request to $TESTCASE_ROOT/worktree/../upstream-repo
  [-] Fetching $TESTCASE_ROOT/worktree/../upstream-repo#master
  [-] Checking out a local release-whatever-0.2.0 branch
  [-] Pushing release-whatever-0.2.0 to $TESTCASE_ROOT/worktree/../remote-repo
