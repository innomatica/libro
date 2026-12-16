# Libro

**Libro** is an flutter app for listening to audiobooks and music albums. It supports following public domain audio books and radio dramas:

- [LibriVox: free public domain audiobooks](https://librivox.org)
- [Internet Archive: non-profit library](https://archive.org/)

Just navigate to the content page using the internal browser and it will let you add the resource to your bookshelf.


It also recognises audio resources on WebDAV servers including NextCloud and ownCloud. You can also set up a simple self-hosted WebDAV server using Apache, Lighttpd, or Caddy as long as it supports OPTIONS and PROPFIND protocols.

Directories must follow the following structure:

 `/category/genre/(any number of keywords)/author/(optional volume)/title/`
 
Note that all `(keywords)` must be a single word and `author` must NOT be a single word.
According to this rule, followings are not recognized correctly

 - `/Music/Classical/Ancient Music/John Doe/Gregorian Chant/`: use `Ancient_Music` instead
 - `/Music/Classical/Ancient_Music/Anonymous/Gregorian Chant/`: use `Unknown Composer` instead


# TODO

* thumbnail empty when new book is added
* 