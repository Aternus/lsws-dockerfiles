# LiteSpeed Docker Container

[![Build Status](https://github.com/aternus/lsws-dockerfiles/workflows/docker-build/badge.svg)](https://hub.docker.com/r/aternus/litespeed)
[![docker pulls](https://img.shields.io/docker/pulls/aternus/litespeed?style=flat&color=blue)](https://hub.docker.com/r/aternus/litespeed)
[<img src="https://img.shields.io/badge/slack-LiteSpeed-blue.svg?logo=slack">](litespeedtech.com/slack)
[<img src="https://img.shields.io/twitter/follow/litespeedtech.svg?label=Follow&style=social">](https://twitter.com/litespeedtech)

Install a lightweight LiteSpeed container using a stable Ubuntu 24.04 base image.
The published Docker Hub image namespace for this project is `aternus/litespeed`.

### Prerequisites

* [Install Docker](https://www.docker.com/)

## Building Components

The CI workflow builds LiteSpeed images with supported `lsphp` variants from this repository.

| Component |                                            Version                                            |
|:---------:|:---------------------------------------------------------------------------------------------:|
|   Linux   |                                         Ubuntu 24.04                                          |
| LiteSpeed | [Latest stable version](https://www.litespeedtech.com/products/litespeed-web-server/download) |
|    PHP    |                [Latest stable version](http://rpms.litespeedtech.com/debian/)                 |

## Usage

### Downloading an image

Pull the latest image:

```
docker pull aternus/litespeed:latest
```

Or pull a specific LiteSpeed + PHP tag:

```
docker pull aternus/litespeed:6.3.4-lsphp84
```

Tag policy:
- `:latest` is explicitly published from the workflow `LATEST_PHP_VERSION` (currently `lsphp85`).
- Versioned tags are always published per variant in the format `:<LATEST_LSWS_VERSION>-<PHP_VERSION>` (example: `:6.3.4-lsphp74`).
- `:latest` is not a moving result of matrix job completion order.

### Starting a Container

```
docker run --name litespeed -p 7080:7080 -p 80:80 -p 443:443 -it aternus/litespeed:latest
```

You can also run with Detached mode, like so:

```
docker run -d --name litespeed -p 7080:7080 -p 80:80 -p 443:443 -it aternus/litespeed:latest
```

Tip, you can get rid of `-p 7080:7080` from the command if you don’t need the web admin access.

Default WebAdmin credentials:
- Username: `admin`
- Password: `litespeed`

Note: The container will auto-apply a 15-day trial license. Please contact LiteSpeed to extend the trial, or apply your
own license, [starting from $0](https://www.litespeedtech.com/pricing).

### Adding a sample page

The server should start running successfully, and you should be able to log into the container. Add some files you want
to display with the following command:

```
docker exec -it litespeed bash
```

Your default `WORKDIR` should be `/var/www/vhosts/`, since the default document root path is
`/var/www/vhosts/localhost/html`. Simply add the following command to `index.php`, then we can verify it from the
browser with a public server IP address on both HTTP and HTTPS.

```
echo '<?php phpinfo();' > localhost/html/index.php
```

### Stopping a Container

Feel free to substitute the "litespeed" to the "Container_ID" if you did not define any name for the container.

```
docker stop litespeed
```

## Customization

Sometimes you may want to install more packages from the default image, or some other web server or PHP version which is
not officially provided. You can build an image based on an existing image. Here’s how:

1. Download the dockerfile project
2. `cd` into the project directory
3. Edit the Dockerfile here if necessary
4. Build, feeling free to substitute server and PHP versions to fit your needs

For example:

```bash
git clone https://github.com/aternus/lsws-dockerfiles.git
cd lsws-dockerfiles/template
bash build.sh --lsws 6.3.4 --php lsphp84
```

The local build script default image target is:

```text
aternus/litespeed
```

If you need a different Docker Hub author/repository, update `BUILDER` and/or `REPO` in
`template/build.sh` before running `--push`.

Example push flow:

```bash
docker login
cd template
bash build.sh --lsws 6.3.4 --php lsphp84 --arch linux/amd64,linux/arm64 --push
```

## Support & Feedback

If you still have a question after using LiteSpeed Docker, you have a few options.

* Join [the GoLiteSpeed Slack community](https://litespeedtech.com/slack/) for real-time discussion
* Post to [the LiteSpeed Forums](https://www.litespeedtech.com/support/forum/) for community support
* Reporting any issue on [Github lsws-dockerfiles](https://github.com/aternus/lsws-dockerfiles/issues) project

**Pull requests are always welcome** 
