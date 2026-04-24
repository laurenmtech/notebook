# Notes Over Docs (iPad MVP)

This starter project gives you an iPad app flow to:

1. Sign in with Google.
2. List your Google Docs from Drive.
3. Export a selected Google Doc as PDF.
4. Import local PDF, DOC, or DOCX files from Files.
5. Draw notes over the document with Apple Pencil.
6. Save and restore your drawing locally per document.
7. Export and share an annotated PDF.

## What is in this folder

- `App/NotesOverDocsApp.swift`: App entry point.
- `App/ContentView.swift`: Google Docs list and import flow.
- `App/Services/GoogleDocsImportService.swift`: Google auth + Drive API calls.
- `App/Services/LocalDocumentImportService.swift`: Local PDF/Word import + Word to PDF conversion.
- `App/Services/AnnotationStore.swift`: Local drawing persistence.
- `App/Views/DocumentAnnotatorView.swift`: PDF + PencilKit screen.
- `App/Views/PDFDocumentView.swift`: PDFKit wrapper.
- `App/Views/PencilCanvasView.swift`: PencilKit wrapper.

## Xcode setup (required)

This workspace is on Linux, but iPad apps must be built on macOS with Xcode.

### Fast start on macOS

1. Install prerequisites:
   - Xcode 15+
   - Homebrew
   - `xcodegen` via `brew install xcodegen`
2. Generate project:
   - Run `./scripts/bootstrap-macos.sh`
3. Open `NotesOverDocs.xcodeproj` in Xcode.
4. In target Signing & Capabilities:
   - Set your Apple Team.
   - Set a unique bundle id in `project.yml` if needed.
5. Configure Google OAuth:
   - In Google Cloud Console, enable Google Drive API.
   - Create iOS OAuth client using your bundle id.
   - Put the iOS client id in `Config/Info.plist` for `GIDClientID`.
   - Add URL Type scheme in Xcode using your reversed client id (for example: `com.googleusercontent.apps.1234567890-abcdef`).
6. Build and run on iPad or iPad Simulator.

### Manual setup alternative

If you do not want XcodeGen, you can still create a new SwiftUI iOS app in Xcode and copy files from `App/`.

## Important notes

- This MVP exports Google Docs to PDF and annotates that PDF.
- Annotations are page-anchored using PDF page overlay views, so Apple Pencil notes stay aligned while zooming and scrolling.
- Drawings are stored in `UserDefaults` by document id.
- Google import requires a signed-in user with permission to the selected Docs.
- Local DOC/DOCX files are converted to PDF in app before annotation.

## Next upgrades for production

- Cloud sync (iCloud/Firestore/Supabase) for annotations.
- Undo/redo history and annotation layers.
- Better export fidelity for vector-accurate text and ink compositing.
