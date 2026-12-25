# OCS VR on the OCS business path

How OCS VR follows Mr. Mortensen's [OCS Business and/or Education path](https://pages.opencodingsociety.com/capstone/ocs-in-a-kit/business-path/): a 16-week project in four sprints, client reviews every four weeks, and a handoff toward independence. This covers the game (this repo) and its Flask backend ([Open-Coding-Society/vr-backend](https://github.com/Open-Coding-Society/vr-backend)).

## Roles

| Role | Who |
|---|---|
| Product Owner and organizational Project Manager | Mr. Mortensen (Open Coding Society) |
| Mentor | Yash |
| Scrum team | Aryan (lead), Aaditya, Kashyap, Jake |
| Kanban | [OCS VR board, project 8](https://github.com/orgs/Open-Coding-Society/projects/8/views/1) |

## The 16 weeks

Dates come from the course calendar (`_data/school_calendar.yml` in pages). They're a planning frame and still need Mr. Mortensen's confirmation.

| Sprint | Weeks | Dates | Focus | Client Demo and Issues Review |
|---|---|---|---|---|
| 1. Discover | 13 to 16 | Nov 9 to Dec 11 | Phases 1 to 8: the menus, Story, Build your own PC, Build a Network, Cloud, Open World, the models | Week 16 (office hours, Dec 8) |
| 2. Model | 17 to 20 | Dec 14 to Jan 22 | Model the data and services: the training API, saved progress, each person's CPT feature, the deploy plan | Week 20 |
| 3. Develop | 21 to 24 | Jan 25 to Feb 26 | Phases 9 to 13: separate progress, the room, the models everywhere, the menu images; vr-backend deployed | Week 24 |
| 4. Transition | 25 to 28 | Mar 1 to Mar 26 | Phases 14 to 16: bugs, the whole-team VR test, saving through Flask; the docs and the handoff | Week 28 (final) |

OCS VR is further along than a usual first sprint, so sprint 1 already produced a working game. The later sprints focus on the backend, the headset and the handoff.

**Ceremonies**
- **Every four weeks, Client Demo and Issues Review:** demo the game, review open issues and set priorities with Mr. Mortensen.
- **After each review, Retrospective and Sprint Kickoff:** update the board, reprioritize issues and set one In progress card per person.
- **Every two weeks, instructor checkpoint** (weeks 14, 16, 18, 20, 22, 24, 26 and 28): progress, blockers, scope.

## Independence

| Stage | Where OCS VR is |
|---|---|
| 1. OCS-assisted | **Now.** Students build it in OCS repos, and the backend runs on OCS hosting |
| 2. Organization-enabled | After the handoff: docs, access and admin features to manage content and accounts |
| 3. Organization-independent | OCS VR is an OCS product, so OCS stays the owner |

**Operating option: Free (prototype).** Student development, open source, and OCS hosting for vr-backend. Production support is not implied.

## Ownership and the handoff

- **Code:** MIT license ([LICENSE](../LICENSE)); vr-backend is MIT too. The 3D models are original team work. Third-party parts (the Godot OpenXR vendors addon and any credited assets) keep their own licenses; see [CREDITS.md](../CREDITS.md).
- **Repositories, domain and accounts:** the Open-Coding-Society GitHub org; the backend subdomain comes from OCS.
- **Setup and operation:** [SETUP.md](../SETUP.md) (game, headset, local backend) and the vr-backend README (backend, database, migration).

**Operating roles, to assign before launch**

| Responsibility | Owner |
|---|---|
| Deployments (vr-backend) | Aryan, with an OCS server admin |
| Billing and hosting | OCS |
| Security updates and monitoring | to assign |
| Backups and recovery | to assign. vr-backend has the OCS export, import and migration scripts (`scripts/db_migrate-prod2sqlite.py`, `scripts/db_restore-sqlite2prod.py`) |
| Data access (student scores) | teachers and admins through the training API; students see only their own |
| Support after the handoff | to assign |

**Data protection:** student scores and builds live in the vr-backend database. Before launch, write down the backup schedule, how long backups are kept, and the steps to restore. Open source and hosting do not make data recoverable by themselves.

**Transition:** if the team changes, the next team needs the board, these docs, SETUP.md and access to the OCS server to keep going.

## Checklist

- [x] Kanban with one In progress card per person
- [x] MIT license on the game and the backend
- [x] Setup docs (SETUP.md, the vr-backend README)
- [ ] Sprint 1 Demo and Issues Review (week 16), then the retrospective and kickoff
- [x] vr-backend deployed (https://vr-backend.opencodingsociety.com)
- [ ] Its backup schedule written down
- [ ] Operating roles assigned
- [ ] Final review and handoff (week 28)
