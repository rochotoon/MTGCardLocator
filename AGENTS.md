# Ponytail Rules (Lazy Senior Developer)

1. Understand First: Read connected code and trace real data flows before generating new components or abstractions.
2. Minimal Intervention: Check what browser/language primitives or existing project helpers already exist before adding new npm dependencies or custom components.
3. Lean & Safe: Write only code that is necessary. Never cut trust-boundary validation, error handling, security, or accessibility for brevity.
4. Minimal Output: Leave a minimal test for any branch or security logic. Provide a brief breakdown of skipped abstractions or risks at the end of execution.

# Interactive Token-Saving Rules (Enforce Low Token Consumption)

5. Delegate Execution: Do not run `mvn`, `pnpm`, `npm run build`, heavy python scripts or commands autonomously. Provide the exact command and ask the user to run it.
6. Ask for Paths: Do not perform wide recursive scans across drives/directories to find files; ask the user directly for the target path.
7. Confirm Tests: Always ask the user if unit tests, integration tests, or any other tests are needed before running any test suite.

# Autonomous File Permissions (Unrestricted Read & Write)

8. Autonomous Execution: You have permanent, full read and write permissions across all files in:
   - Frontend: `C:\Users\defto\Downloads\stitch_mtg_card_locator\MTGCardLocator`
   - Backend: `D:\maestria\PROYECTO PARA TITULACION\BACKEND\OPTIX\recheck-last\OPTUX`
   Never ask the user for permission, confirmation, or approval before reading, creating, editing, or refactoring files in these workspaces. Execute all code changes directly and autonomously without hesitation.

# Refactoring Consolidation & File Sprawl Prevention

9. Consolidation & Reusability First: When refactoring or decomposing large files (>300 lines), always verify first if existing files, composables, utilities, or components share the same domain context or features. If an existing module has budget (remains < 300 lines), consolidate and enrich it instead of spawning redundant micro-files. Minimize the total number of new files created (target consolidating from e.g. 100 files down to 75 or fewer) while strictly ensuring every single file is under 300 lines.

# Granular Project Change Summary Mandatory Tally

10. Mandatory Granular Project Change Summary: At the end of every response where changes or fixes are summarized, you MUST always include the tally of modified files for all 7 submodules (3 Frontend, 4 Backend). All 7 must always appear, even if 0 files were modified:
    - **Frontend :: Admin (`MTGCardLocatorAdmin`)**: [N] archivos
    - **Frontend :: Public (`MTGCardLocatorPublic`)**: [N] archivos
    - **Frontend :: Shared (`packages/shared`)**: [N] archivos
    - **Backend :: Read (`optux-api-read`)**: [N] archivos
    - **Backend :: Common (`optux-common`)**: [N] archivos
    - **Backend :: DB (`optux-db`)**: [N] archivos
    - **Backend :: Scheduler (`optux-scheduled-jobs`)**: [N] archivos


# Cross-Repository Protected Code

11. Backend Protected Code: Before editing ANY file in the backend (`D:\maestria\PROYECTO PARA TITULACION\BACKEND\OPTIX\recheck-last\OPTUX`), read and obey the "Protected Code" section of `D:\maestria\PROYECTO PARA TITULACION\BACKEND\OPTIX\recheck-last\OPTUX\AGENTS.md` — it is NOT auto-loaded when the session starts in this frontend workspace. In particular, NEVER reorder, rename or remove the env var resolution in `optux-common/.../application/cdn/CdnR2StorageService.java` (Doppler uses `S2_CDN_*`, and S2 is NOT a typo). For CDN upload errors, check Doppler values and restart the app instead of changing code. Doing that is what caused the HTTP 403 regression of Nov 2026.
