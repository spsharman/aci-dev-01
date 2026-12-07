# Contributing to aci-dev-01

These steps are for https://github.com/spsharman/aci-dev-01.

You clone that repo, do each change on its own **branch**, and send it back as a **pull request**. A pull request is a request for Steve to look at your change and merge it into `main`.

## One-time setup

1. Create a GitHub account if you do not already have one, and send Steve your GitHub username so he can give you access.
2. Install Git: https://git-scm.com/downloads
3. Tell Git who you are. Use the same email as your GitHub account:

```bash
git config --global user.name "Your Name"
git config --global user.email "you@example.com"
```

## 1. Copy the repo onto your computer

```bash
git clone https://github.com/spsharman/aci-dev-01.git
cd aci-dev-01
```

The first time Git talks to GitHub it will ask you to sign in. Follow the browser prompt.

## 2. Get the latest code

Do this every time you start new work, so you are building on the current version.

```bash
git checkout main
git pull
```

`git pull` downloads the latest `main` branch and updates your local `main`.

## 3. Make a branch for your change

A branch is a separate line of work. Leave `main` as it is and put each change on its own branch.

```bash
git checkout -b short-description
```

Example: `git checkout -b fix-common-subnet`

## 4. Make the change

Edit the files in this folder with any editor. Your tenant files live in `tn-fgandola/`. When you are done, see what Git noticed:

```bash
git status
```

Keep passwords, API tokens, and local env files on your machine. This repo ignores `diagrams/.env`. If you need APIC credentials, copy the example and edit the copy:

```bash
cp diagrams/.env.example diagrams/.env
```

## 5. Save the change with a commit

Stage the files you want to include, then commit them with a short message that says what you changed:

```bash
git add path/to/file
git commit -m "Fix the common tenant subnet range"
```

`git add .` stages every changed file in the folder. Check `git status` first so a credentials file is not included.

## 6. Upload the branch

```bash
git push -u origin short-description
```

Use the same branch name you created in step 3. Later commits on this branch only need:

```bash
git push
```

## 7. Open a pull request

1. Open https://github.com/spsharman/aci-dev-01
2. GitHub usually shows a banner, **Compare & pull request**. Click it.
3. If the banner is missing, open **Pull requests**, then **New pull request**, and choose your branch.
4. Check the direction of the request:
   - **base:** `main`
   - **compare:** `short-description`
5. Write a short title and a few lines on what you changed and how to check it.
6. Click **Create pull request**.

Steve reviews it on GitHub. The conversation stays on that pull request.

## 8. Update the pull request

When a change is requested, stay on the same branch, edit the files, then commit and push again:

```bash
git add path/to/file
git commit -m "Update the subnet after review"
git push
```

The existing pull request updates on its own. Open a new pull request only for a new piece of work.

## 9. Start the next change

After your pull request is merged, update `main`, then make a new branch:

```bash
git checkout main
git pull
git checkout -b next-change
```

**Day-to-day loop:** pull latest `main`, make a new branch, edit, commit, push, open a pull request.
