# Docker lab recording and submission

Use the commands in the [build guide](opensource-project/README.md). Record the browser and terminal in a legible font. Keep credentials, personal notifications and private windows off screen. Preserve the actual command output, including any warnings.

| Approximate time | Show | Explain in your own words |
| --- | --- | --- |
| 0–1 min | [PyCQA/bandit](https://github.com/PyCQA/bandit), release, README and license | Why scanning Python source matters for the Flask service and what the Apache-2.0 license identifies. |
| 1–2 min | Docker client and server, clone, commit, folders and requirements | Bandit parses Python and runs plugins. Identify one plugin and the upstream build requirements. |
| 2–4 min | Lab Dockerfile, `build.sh --troubleshoot` and the metadata error | Say explicitly that this reproduces a packaging problem. Show why the exported source lacks history, where the version comes from and what changes in the retry. |
| 4–5 min | Successful build output if observed, image ID, `run.sh` and report | Explain the non-root user, offline execution, read-only mount, scanner exit code and review result. A CLI starts, prints output and exits. |
| 5–6 min | Finding location, Section 3 publish setting and Section 5 workflow | Compare the container listener with the host mapping. Show the actual CI run if available. Explain what would stop the build. |

The timing is a suggested outline for the separate lab. For the final walkthrough, show the subfolder, rerun the scan and summarize the packaging fix.

## Notes to finish from your recording

- Record the source URL, release commit, Docker version and final image ID.
- Keep the commands, build log, exact warnings and resolutions. Capture the terminal with the version and scan results as `final/section7/screenshots/25-opensource-project.png`.
- Record actual counts, scan and review exit codes, and any differences from the reference run. Include the repository link to your integration once merged.
- Submit the upstream URL, project name and purpose, build steps, outcome evidence, video and a personal reflection through the course submission page. The final repository copy is separate from the lab submission.

## Reflection draft to personalize after the run

I chose Bandit because it let me review the Python code that starts my Flask service. Building it from an exported source tree showed me why a package can fail before the application even starts. The build tool needed version information that the export left behind. Passing the verified release version let Docker build the wheel without copying the Git history. The most useful finding was the warning about listening on every interface. I learned to check both the process inside a container and the port published on the host before deciding who can reach a service.
