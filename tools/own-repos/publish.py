#!/usr/bin/env python3
"""Gives every resource of this pack a GitHub repository of its own, with its history and its releases.

  publish.py prepare            put LICENSE and the links line in every resource folder (then commit)
  publish.py check              what would happen, per resource; changes nothing
  publish.py go [name ...]      make or update the repositories and their releases

This pack stays the place where we work. A repository gets the commits that touched its folder (git subtree split),
so nobody edits it by hand: a pull request there is taken over here and comes back with the next run.
A version that has no release yet gets one, with <name>-<version>.zip and SHA256SUMS.txt.
repos.json holds the text of each repository; "hold": true keeps a resource away until it has been played.
Needs git and gh (GIT and GH name them when they are not in the path) and a clean, pushed main."""
import hashlib, json, os, re, subprocess, sys, tempfile
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import release_zips as rz

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
GIT, GH = os.environ.get("GIT", "git"), os.environ.get("GH", "gh")
MARK = "<!-- links -->"


def run(*a, ok=True, cwd=ROOT):
    p = subprocess.run(a, cwd=cwd, capture_output=True, text=True)
    if ok and p.returncode: sys.exit(f"error: {' '.join(a[:6])}: {(p.stderr or p.stdout).strip()[-600:]}")
    return p.stdout.strip() if p.returncode == 0 else None


def load():
    return json.load(open(os.path.join(HERE, "repos.json"), encoding="utf-8"))


def page(d, name):
    i = d["resources"][name].get("page")
    return f"{d['site']}/resources/r/{i}-{name}" if i else f"{d['site']}/resources/r/{d['pack_page']}"


def core(name):
    s = open(os.path.join(ROOT, "resources", name, "resource.lua"), encoding="utf-8").read()
    return re.search(r"^\s*min_core_version\s*['\"]([\w.]+)", s, re.M)[1]


def links(d, name):
    r = d["resources"][name]
    nexus = r.get("nexus")
    get = f"[Nexus Mods](https://www.nexusmods.com/7daystodie/mods/{nexus})" if nexus else \
        f"[Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/{d['pack_nexus']})"
    curse = r.get("curseforge")
    get += f" · [{'CurseForge' if curse else 'CurseForge, in the pack'}](https://www.curseforge.com/sdtd/mods/{curse or d['pack_curseforge']})"
    home = "d8-addons" if r.get("hold") else name          # a resource on hold has no repository of its own yet
    return (f"{MARK}\n**Page:** [{name} on day8.steelhullstudio.nl]({page(d, name)}) · **Download:** {get} · "
            f"[GitHub releases](https://github.com/{d['owner']}/{home}/releases)\n\n"
            f"A free resource for servers of 7 Days to Die 3.5 that run [Day8]({d['site']}/), Day8Core {core(name)} or newer. "
            f"Install: copy `resources/{name}` from the download into your server folder, add `ensure {name}` to `day8.cfg` "
            f"and restart the server; players get it through the Day8 Launcher. "
            f"Questions, bugs and ideas: [issues](https://github.com/{d['owner']}/{home}/issues).\n{MARK}\n")


def prepare(d):
    lic = open(os.path.join(ROOT, "LICENSE"), encoding="utf-8").read()
    for name in d["resources"]:
        f = os.path.join(ROOT, "resources", name)
        open(os.path.join(f, "LICENSE"), "w", encoding="utf-8").write(lic)
        p = os.path.join(f, "README.md")
        s = open(p, encoding="utf-8").read()
        s = re.sub(re.escape(MARK) + r".*?" + re.escape(MARK) + r"\n\n?", "", s, flags=re.S)
        head, _, rest = s.partition("\n")
        if not head.startswith("# "): sys.exit(f"error: {name}/README.md does not start with a title")
        open(p, "w", encoding="utf-8").write(f"{head}\n\n{links(d, name)}\n{rest.lstrip(chr(10))}")


def version(commit, name):
    m = re.search(r"^\s*version\s*[=(]?\s*['\"]([\w.+-]+)", run(GIT, "show", f"{commit}:resources/{name}/resource.lua"), re.M)
    return m[1] if m else sys.exit(f"error: {name} has no version")


def publish(d, name, go):
    r, repo, commit = d["resources"][name], f"{d['owner']}/{name}", "origin/main"
    if r.get("hold"): print(f"{name}: on hold"); return
    v = version(commit, name)
    split = run(GIT, "subtree", "split", "-q", "-P", f"resources/{name}", commit).split()[-1]
    there = run(GH, "api", f"repos/{repo}", "--jq", ".visibility", ok=False)
    tags = (run(GH, "release", "list", "-R", repo, "--json", "tagName", "--jq", ".[].tagName", ok=False) or "").split() if there else []
    print(f"{name}: {'update' if there else 'NEW'} {split[:9]}, release v{v}: {'there' if 'v' + v in tags else 'NEW'}", flush=True)
    if not go: return
    url = f"https://github.com/{repo}.git"
    if not there:
        run(GH, "repo", "create", repo, "--public", "--disable-wiki", "--description", r["about"][:340], "--homepage", page(d, name))
    run(GIT, "push", "-q", url, f"{split}:refs/heads/main")          # never forced: history here only grows
    topics = sorted(set(d["topics"] + r.get("topics", [])))[:20]
    run(GH, "repo", "edit", repo, "--description", r["about"][:340], "--homepage", page(d, name),
        *[x for t in topics for x in ("--add-topic", t)])
    if "v" + v in tags: return
    files = rz.pick(rz.committed(ROOT, commit), name)
    files["README.md"] = files[f"resources/{name}/README.md"]
    with tempfile.TemporaryDirectory() as t:
        z = os.path.join(t, f"{name}-{v}.zip")
        rz.write_zip(z, files, rz.stamp(ROOT, commit))
        s = os.path.join(t, "SHA256SUMS.txt")
        open(s, "w").write(f"{hashlib.sha256(open(z, 'rb').read()).hexdigest()}  {name}-{v}.zip\n")
        n = os.path.join(t, "notes.md")
        open(n, "w", encoding="utf-8").write(
            f"{r['about']}\n\n{r.get('news', '') and r['news'] + chr(10) + chr(10)}"
            f"**Install:** unzip `{name}-{v}.zip` into the server folder, add `ensure {name}` to `day8.cfg` and restart the server. "
            f"Players get it through the Day8 Launcher.\n\n**Updating:** replace the folder; your `config.lua` stays.\n\n"
            f"More about it: {page(d, name)}\n")
        run(GH, "release", "create", "v" + v, "-R", repo, "--target", split, "--title", f"{name} {v}", "--notes-file", n, z, s)


def main():
    a = sys.argv[1:]
    if not a or a[0] not in ("prepare", "check", "go"): sys.exit(__doc__)
    d = load()
    have = set(os.listdir(os.path.join(ROOT, "resources")))
    if have != set(d["resources"]): sys.exit(f"error: repos.json and resources/ differ: {sorted(have ^ set(d['resources']))}")
    if a[0] == "prepare": return prepare(d)
    names = a[1:] or list(d["resources"])
    for n in names:
        if n not in d["resources"]: sys.exit(f"error: no resource {n}")
        publish(d, n, a[0] == "go")


if __name__ == "__main__": main()
