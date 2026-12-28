#!/bin/sh

# Claude Code runs this before every Bash command (.claude/settings.json). A command that may open
# or edit a merge request goes to engsys, which checks its body against the vcs block of
# .engsys/project.yaml. Git has no hook for this, because the body never enters the repository.
set -eu

payload=$(cat)
case "$payload" in *'gh pr '*|*'gh '*' pr '*|*'glab mr '*|*'glab '*' mr '*) ;; *) exit 0 ;; esac
# createdAt 이나 --updated-after 같은 말은 요청을 열거나 고치는 동작이 아니다.
case "$payload" in *create[!a-z]*|*new[!a-z]*|*edit[!a-z]*|*update[!a-z]*) ;; *) exit 0 ;; esac

root=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
# 세션이 로그인 셸에서 뜨지 않으면 PATH 에 engsys 가 없다. 그때는 이 프로젝트가 잠근 revision 을 앞선 명령이
# 풀어 둔 자리에서 찾는다. engsys 의 checkout 이 바로 그 revision 이면 풀어 둔 것이 없다.
engsys=$(command -v engsys) || {
  revision=$(sed -n "s/^  revision: ['\"]*\([0-9a-f]*\).*/\1/p" "$root/.engsys/lock.yaml")
  engsys="${ENGSYS_CACHE_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/engineering-system}/releases/$revision/bin/engsys"
}
# exit 2 여야 명령이 멈춘다. 검사하지 못한 요청을 통과시키지 않는다.
if [ ! -x "$engsys" ]; then
  printf '%s\n' 'engsys was not found, so the merge request body cannot be checked.' \
    'Clone github.com/pis-o-cake/engineering-system, run ./install.sh in it and start a new session.' >&2
  exit 2
fi
printf '%s' "$payload" | "$engsys" vcs merge-request-hook --project "$root" || exit 2
