# File Based Exercise Media Storage

Exercise icons and media will be imported and stored as app-owned files in app storage, while SQLite stores paths and metadata. The app does not keep live references to the user's Photos/Gallery items. Compression is deferred beyond the prototype; file-based storage still avoids growing the database with image and video blobs and keeps media handling, migrations, and query performance simpler.
