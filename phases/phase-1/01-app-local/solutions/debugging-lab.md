# Solution · 1.1 debugging lab: "it works on my machine"

> Not linked from the module. Try it first.

## The cause

`app/main.py` imports `dotenv` (the package **`python-dotenv`**), but neither requirements file lists it. The teammate installed it into their own venv by hand at some point, so everything works there. A fresh clone installs only what the files list, so the import fails before a single test can run.

## Diagnosis path

**1. Read the traceback, bottom up:**

```text
ImportError while importing test module '…/adp-debug/fresh/tests/test_health.py'.
…
app/main.py:4: in <module>
    from dotenv import load_dotenv
E   ModuleNotFoundError: No module named 'dotenv'
```

The test file imports `app.main`, and line 4 of `app/main.py` imports `dotenv`. So it's the **app** that needs it, not only the tests.

**2. Compare the two environments:**

```bash
cd ~/adp-debug
diff <(teammate/.venv/bin/pip freeze) <(fresh/.venv/bin/pip freeze)
# 18d17
# < python-dotenv==1.2.4
```

Exactly one difference: the teammate's venv has `python-dotenv==1.2.4`; the fresh one doesn't. And:

```bash
grep -i dotenv fresh/app/requirements.txt fresh/requirements-dev.txt      # no output: it's in neither file
```

(The module name and the package name differ: you `import dotenv`, but you `pip install python-dotenv`. That's common. `pip show python-dotenv` in the teammate's venv confirms which package provides it.)

**3. Which file?** The app imports it at start-up, so the app can't run without it: it belongs in **`app/requirements.txt`**, the file that lists what the app needs to *run*. `requirements-dev.txt` includes that file with `-r`, so tests get it too. Putting it only in `requirements-dev.txt` would make the tests pass and the app fail wherever only the runtime file is installed.

## The fix

Add the exact version the teammate has, keeping the file sorted like the rest:

```bash
cd ~/adp-debug/fresh
echo 'python-dotenv==1.2.4' >> app/requirements.txt
LC_ALL=C sort -f -o app/requirements.txt app/requirements.txt     # LC_ALL=C: sort the same way on every computer
```

Then prove it the only way that counts, a brand-new venv from the files:

```bash
deactivate 2>/dev/null; rm -rf .venv && python3 -m venv .venv
.venv/bin/pip install -q -r requirements-dev.txt && .venv/bin/python -m pytest -q      # 2 passed
git diff --stat                                                                        # app/requirements.txt | 1 +
```

`python-dotenv` itself depends on nothing else, so one line is enough. If a package you add *does* pull in others, the reliable way is: fresh venv, `pip install` the exact versions, `pip freeze > app/requirements.txt` (as in Lab 1).

**Also acceptable:** removing the `.env` feature (the import and `load_dotenv()`), if the team decides it isn't wanted. What isn't a fix: `pip install python-dotenv` by hand in the fresh venv. The tests would pass, and the next fresh clone would fail exactly the same way.

## Model explanation

`app/main.py` imports `dotenv`, but `python-dotenv` was only in the teammate's hand-built venv and in neither requirements file; `diff` of the two `pip freeze` lists showed it as the only difference, and pinning `python-dotenv==1.2.4` in `app/requirements.txt` made a brand-new venv pass.
