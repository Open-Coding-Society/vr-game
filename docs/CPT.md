# OCS VR: AP CSP Create performance tasks

Each teammate does their own AP CSP Create performance task (CPT) as part of OCS VR. This page keeps one row per person, so no two CPTs are the same. Change your own row when your plan changes, and ask in the team Drive before you take an idea that's close to someone else's.

## Who's doing what

| Person | Feature | Procedure | List | Input | Output | Files | PR | Video |
|---|---|---|---|---|---|---|---|---|
| Aryan | PC Build Checker | `check_build(parts)` | `parts`, the chosen PC parts; `problems`, every rule the build fails | Six part menus and a build name on a web page | The score, compatible or not, the problems, the watts needed and the saved builds | vr-backend `model/pc_build.py` and `api/pc_build_api.py`; vr-game-frontend `/capstone/ocsvr/pc-builder/` | vr-backend #3 (plan #2, graded 0.9/1) | Week 19 |
| Aaditya | Route Finder | `find_route(links, start, goal)` | `links`, the network's cables, each up or broken | Start and goal menus, and clicking links to break them | The route drawn hop by hop, or "no route" | vr-backend `model/route.py` and `api/route_api.py`; vr-game-frontend `/capstone/ocsvr/route-finder/` | vr-backend #5 and #10 (plan #4, graded 0.9/1) | Week 19 |
| Kashyap | To confirm (suggested: merging Free Play and Story progress) | To confirm (suggested: `merge_progress(free_play, story)`) | | | | | | |
| Jake | Personal Best | `best_by_mission(attempts, mission_id)` | `attempts`, the learner's finished mission runs (score, time, tries) | A menu of the missions you have finished, on a web page | Your runs, best score, fastest time and how much you improved on that mission | vr-backend `model/personal_best.py` and `api/personal_best_api.py`; vr-game-frontend `/capstone/ocsvr/personal-best/` | vr-backend #7 (plan #6) | Not started |

## What counts as "the same thing"

Two CPTs overlap when they share any of these:
- the same list (PC parts, network links, mission attempts, saved progress);
- the same kind of procedure (compatibility checks, routing, scoring attempts, merging progress);
- the same output page.

So these are taken: part compatibility, power and watts, missing parts and scoring a build (Aryan); routes through a network and broken links (Aaditya); a learner's best score, fastest time and improvement on one mission (Jake).

## College Board rules to remember

From the [AP CSP Course and Exam Description](https://apcentral.collegeboard.org/media/pdf/ap-computer-science-principles-course-and-exam-description.pdf) (CED):
- The program needs **student-developed** code with an input, a list, a procedure with a parameter, an algorithm with sequencing, selection and iteration, a call to the procedure, and an output ([p. 205](https://apcentral.collegeboard.org/media/pdf/ap-computer-science-principles-course-and-exam-description.pdf#page=205)).
- The procedure in your Personalized Project Reference **must be written by you** ([p. 207](https://apcentral.collegeboard.org/media/pdf/ap-computer-science-principles-course-and-exam-description.pdf#page=207)). Calls to existing code or libraries don't count ([p. 199](https://apcentral.collegeboard.org/media/pdf/ap-computer-science-principles-course-and-exam-description.pdf#page=199)).
- AI may only help you understand, assist and debug, and you must be able to explain every line ([p. 178](https://apcentral.collegeboard.org/media/pdf/ap-computer-science-principles-course-and-exam-description.pdf#page=178)). Code AI helped write gets the comment *This code was generated using [tool name]* ([p. 179](https://apcentral.collegeboard.org/media/pdf/ap-computer-science-principles-course-and-exam-description.pdf#page=179)).
- Partners can build together, but the **video and the written responses are done alone** ([p. 204](https://apcentral.collegeboard.org/media/pdf/ap-computer-science-principles-course-and-exam-description.pdf#page=204)).
- No one-element list, and the selection and iteration have to change the result ([pp. 196](https://apcentral.collegeboard.org/media/pdf/ap-computer-science-principles-course-and-exam-description.pdf#page=196) and [198](https://apcentral.collegeboard.org/media/pdf/ap-computer-science-principles-course-and-exam-description.pdf#page=198)).

## Where CPT code goes

Full-stack CPTs go in [vr-backend](https://github.com/Open-Coding-Society/vr-backend), which Aryan owns, following his PC Build Checker (vr-backend #3):
- your own `model/<feature>.py` and `api/<feature>_api.py`, registered in `main.py`;
- your routes in `model/dataconfigs/permissions.json`, sorted by path, then method;
- backup support for any new table (the README's "Adding a new model?");
- your own `scripts/verify_<feature>.py`, and the repo's verify scripts passing before the PR;
- one PR from your own branch, which Aryan reviews and merges. Don't change anyone else's files.

The page goes in a separate PR to [vr-game-frontend](https://github.com/Open-Coding-Society/vr-game-frontend).
