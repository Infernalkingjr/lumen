"""GitHub through the gh command that is already signed in. Pigeon never sees its key."""
import base64
import json
import re
import subprocess
from pathlib import Path

from ..account import PigeonError
from .base import Connector, action
from .net import quote, short
from .store import program


def gh():
    return program("gh", Path.home() / ".local/share/mise/shims/gh")


class GitHub(Connector):
    id, name, icon = "github", "GitHub", "code"
    about = "Your repositories, issues, pull requests and builds."

    def connected(self):
        if not gh():
            return False, "Needs the gh command."
        try:  # Only the account's name, read from gh's own settings.
            who = subprocess.run([gh(), "config", "get", "-h", "github.com", "user"], capture_output=True, text=True, timeout=10).stdout.strip()
        except (OSError, subprocess.TimeoutExpired):
            who = ""
        return bool(who), who or "Run gh auth login in a terminal."

    def _api(self, path, method="GET", body=None, **params):
        command = [gh(), "api", "--hostname", "github.com", "--method", method, path]
        for key, value in params.items():
            if value != "":
                command += ["-f", f"{key}={value}"]
        if body is not None:
            command += ["--input", "-"]
        try:
            done = subprocess.run(command, input=json.dumps(body) if body is not None else None, capture_output=True, text=True, timeout=40)
        except (OSError, subprocess.TimeoutExpired):
            raise PigeonError("GitHub didn't answer.") from None
        if done.returncode:
            words = done.stderr.strip().splitlines()
            raise PigeonError("GitHub couldn't do that: " + short(words[-1] if words else "no reason given", 200))
        try:
            return json.loads(done.stdout or "null")
        except ValueError:
            raise PigeonError("GitHub sent something Pigeon can't read.") from None

    def _repo(self, repo):
        """owner/name; just a name means one of the user's own."""
        repo = repo.strip().removeprefix("https://github.com/").strip("/")
        if re.fullmatch(r"[\w.-]+", repo):
            repo = f"{self.connected()[1]}/{repo}"
        if not re.fullmatch(r"[\w.-]+/[\w.-]+", repo) or ".." in repo:
            raise PigeonError("Write the repository as owner/name.")
        return repo

    @staticmethod
    def _issue(i):
        return {"number": i["number"], "title": i["title"], "state": i["state"], "by": i["user"]["login"], "updated": i["updated_at"], "url": i["html_url"]}

    @action("The user's repositories, last changed first", limit="how many")
    def repos(self, limit: int = 30):
        return [{"name": r["full_name"], "about": r["description"] or "", "private": r["private"], "language": r["language"] or "", "stars": r["stargazers_count"],
                 "issues": r["open_issues_count"], "pushed": r["pushed_at"], "url": r["html_url"]}
                for r in self._api("user/repos", sort="pushed", affiliation="owner", per_page=max(1, min(limit, 100)))]

    @action("Unread notifications")
    def notifications(self):
        return [{"title": n["subject"]["title"], "type": n["subject"]["type"], "repo": n["repository"]["full_name"], "why": n["reason"], "updated": n["updated_at"]}
                for n in self._api("notifications", per_page=50)]

    @action("Issues in a repository", repo="owner/name", state="open, closed or all")
    def issues(self, repo: str, state: str = "open"):
        return [self._issue(i) for i in self._api(f"repos/{self._repo(repo)}/issues", state=state, per_page=50) if "pull_request" not in i]

    @action("Pull requests in a repository", repo="owner/name", state="open, closed or all")
    def pulls(self, repo: str, state: str = "open"):
        return [self._issue(i) for i in self._api(f"repos/{self._repo(repo)}/pulls", state=state, per_page=50)]

    @action("One issue or pull request with its comments", repo="owner/name", number="its number")
    def issue(self, repo: str, number: int):
        repo = self._repo(repo)
        found = self._api(f"repos/{repo}/issues/{number}")
        comments = self._api(f"repos/{repo}/issues/{number}/comments", per_page=50) if found["comments"] else []
        return {**self._issue(found), "text": (found["body"] or "")[:20000],
                "comments": [{"by": c["user"]["login"], "date": c["created_at"], "text": c["body"][:5000]} for c in comments]}

    @action("The latest builds of a repository", repo="owner/name")
    def builds(self, repo: str):
        found = self._api(f"repos/{self._repo(repo)}/actions/runs", per_page=15)
        return [{"name": r["name"], "title": r["display_title"], "branch": r["head_branch"], "status": r["conclusion"] or r["status"], "date": r["created_at"], "url": r["html_url"]}
                for r in found["workflow_runs"]]

    @action("The latest changes in a repository", repo="owner/name", limit="how many")
    def commits(self, repo: str, limit: int = 20):
        return [{"id": c["sha"][:10], "message": short(c["commit"]["message"]), "by": c["commit"]["author"]["name"], "date": c["commit"]["author"]["date"]}
                for c in self._api(f"repos/{self._repo(repo)}/commits", per_page=max(1, min(limit, 100)))]

    @action("A file, or the list of files in a folder", repo="owner/name", path="where it is; the top folder if left out", branch="another branch")
    def file(self, repo: str, path: str = "", branch: str = ""):
        found = self._api(f"repos/{self._repo(repo)}/contents/" + "/".join(quote(p) for p in path.strip("/").split("/") if p not in ("", ".", "..")), ref=branch)
        if isinstance(found, list):
            return [{"name": f["name"], "type": f["type"], "size": f["size"]} for f in found]
        if found.get("encoding") != "base64":
            raise PigeonError("That file is too big to read here.")
        return {"path": found["path"], "text": base64.b64decode(found["content"]).decode("utf-8", "replace")[:100000]}

    @action("Find repositories on GitHub", query="what to look for", limit="how many")
    def search(self, query: str, limit: int = 10):
        found = self._api("search/repositories", q=query, per_page=max(1, min(limit, 50)))
        return [{"name": r["full_name"], "about": r["description"] or "", "stars": r["stargazers_count"], "language": r["language"] or "", "pushed": r["pushed_at"], "url": r["html_url"]}
                for r in found["items"]]

    @action("Open a new issue", write=True, repo="owner/name", title="its title", text="what it says")
    def create_issue(self, repo: str, title: str, text: str = ""):
        return self._issue(self._api(f"repos/{self._repo(repo)}/issues", "POST", {"title": title, "body": text}))

    @action("Comment on an issue or pull request", write=True, repo="owner/name", number="its number", text="the comment")
    def comment(self, repo: str, number: int, text: str):
        return {"url": self._api(f"repos/{self._repo(repo)}/issues/{number}/comments", "POST", {"body": text})["html_url"]}
