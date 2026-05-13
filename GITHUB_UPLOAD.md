# GitHub Upload Steps

## Option A: Upload With GitHub Website

1. Go to GitHub and create a new repository, for example `shi-ye-yun-ye`.
2. Keep it empty at first. Do not initialize with README if you want to upload this folder exactly.
3. Open the repository page.
4. Click **Add file** -> **Upload files**.
5. Drag all files from:

   ```text
   C:\Users\tangz\Desktop\Vision\github_upload\shi-ye-yun-ye
   ```

6. Commit the upload.

## Option B: Upload With Git CLI

Open PowerShell:

```powershell
cd "C:\Users\tangz\Desktop\Vision\github_upload\shi-ye-yun-ye"
git init
git add .
git commit -m "Add shi-ye-yun-ye Codex skill"
git branch -M main
git remote add origin https://github.com/<YOUR_USER_OR_ORG>/shi-ye-yun-ye.git
git push -u origin main
```

Replace `<YOUR_USER_OR_ORG>` with your GitHub username or organization.

## Option C: Upload With GitHub CLI

If `gh` is installed and logged in:

```powershell
cd "C:\Users\tangz\Desktop\Vision\github_upload\shi-ye-yun-ye"
git init
git add .
git commit -m "Add shi-ye-yun-ye Codex skill"
gh repo create shi-ye-yun-ye --public --source=. --remote=origin --push
```

Use `--private` instead of `--public` if you want a private repository.

