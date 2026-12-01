# iCloud sharing: friends see each other's shows

Built on 2026-11-16. It's **switched off** in this build because iCloud needs a paid Apple Developer team, and this Mac's Xcode account is a free Personal Team.

## How it works

- **My shows:** each person has a zone `Shows` in their private iCloud database, holding their `Show` records (caption, date, sticker count, Lock Screen image).
- **Sharing:** that zone is shared with one read-only share link (`CKShare(recordZoneID:)`).
- **Who gets the link:** it rides inside the invite link (`seukku://invite?c=…&n=…&s=<iCloud share link>`) and the face-to-face friend card. So only invited friends get it, and Seukku only accepts real `https://www.icloud.com/…` links from an invite.
- **Joining a friend:** when you add a friend whose card has a share link, Seukku joins their zone. Their shows then appear in Friends from your shared iCloud database. Removed or blocked friends drop out of the grid.
- **Reactions:** a reaction to a friend's show is a `Reaction` record in *your* zone, one per show, so changing it replaces it. The friend reads it from your zone, which is why both people need each other's link.
- **Code:**
  - Mapping (tested): `SeukkuKit/ShowCloud.swift`.
  - The iCloud calls: `Seukku/Services/ShowSync.swift`.
  - The wiring: `AppModel.refreshFromCloud()`. It runs when Friends opens and on pull to refresh.

**Not built yet:**
- Push updates when a friend posts (CKDatabaseSubscription). For now you pull down to refresh.
- Deleting a show from iCloud.
- Stopping sharing with one friend. Removing them hides their shows, but your link still works for them until you reset the share.

## To switch it on

1. Join the Apple Developer Program (paid). Free Personal Teams can't use iCloud.
2. In `project.yml`, set `DEVELOPMENT_TEAM` to the paid team ID.
3. Add the iCloud entitlements to `Seukku/Seukku.entitlements` (via `project.yml` → `entitlements.properties`):
   ```yaml
   com.apple.developer.icloud-container-identifiers:
     - iCloud.app.seukku
   com.apple.developer.icloud-services:
     - CloudKit
   ```
4. In the Apple Developer site (or Xcode → Signing & Capabilities → iCloud), create the container `iCloud.app.seukku`.
5. In `project.yml`, set `SeukkuCloudKitEnabled: true`, then run `xcodegen generate`.
6. Run once with a development build on a device signed in to iCloud. Post a show, and react to one. CloudKit then creates the `Show` and `Reaction` record types in the Development schema. Deploy the schema to Production in the CloudKit Console before TestFlight.

**Testing:** use two iPhones (or Simulators) signed in to **different** Apple IDs.
1. Open Close friends on each and share invite links both ways.
2. Pull to refresh in Friends.

**Why the switch:** creating `CKContainer(identifier:)` without the entitlement crashes the app. So until step 5, `ShowSync` never touches CloudKit, and Friends shows "Friends' shows arrive once iCloud sharing is switched on in this build."
