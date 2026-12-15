# Libro

**Libro** is an flutter app for listening to audiobooks and music albums. It supports following public domain audio books and radio dramas:

- [LibriVox: free public domain audiobooks](https://librivox.org)
- [Internet Archive: non-profit library](https://archive.org/)

Just navigate to the content page using the internal browser and it will let you add the resource to your bookshelf.


It also recognises audio resources on WebDAV servers including NextCloud and ownCloud. You can also set up a simple self-hosted WebDAV server using Apache, Lighttpd, or Caddy as long as it supports OPTIONS and PROPFIND protocols.

Directories must follow following structure:

 `/category/genre/../author/(volume)/title/`

 where `volume` is optional but `author` must be at least two-word long. For example:

 - `/Audiobook/Contemporary/Crime/Jo Nesbo/Wolf Hour` is o.k.
 - `/Music/Ancient/Anonymous/Gregorian Chant/` is not

# TODO

* when registering resource, thumbnail can be stored locally