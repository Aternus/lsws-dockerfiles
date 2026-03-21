# LiteSpeed Docker Container

[![Build Status](https://github.com/aternus/lsws-dockerfiles/workflows/docker-build/badge.svg)](https://hub.docker.com/r/aternus/litespeed)
[![docker pulls](https://img.shields.io/docker/pulls/aternus/litespeed?style=flat&color=blue)](https://hub.docker.com/r/aternus/litespeed)
[<img src="https://img.shields.io/badge/slack-LiteSpeed-blue.svg?logo=slack">](litespeedtech.com/slack)
[<img src="https://img.shields.io/twitter/follow/litespeedtech.svg?label=Follow&style=social">](https://twitter.com/litespeedtech)

Lightweight LiteSpeed container using a stable Ubuntu base image.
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
docker pull aternus/litespeed:6.3.4-lsphp85
```

Tag policy:

- `:latest` is defined by a combination of `LATEST_LSWS_VERSION` and `LATEST_PHP_VERSION`.
- Versioned tags are always published per variant in the format `:<LSWS_VERSION>-<PHP_VERSION>`.

### Starting a Container

```
docker run --name litespeed -p 7080:7080 -p 80:80 -p 443:443 -it aternus/litespeed:latest
```

You can also run with Detached mode, like so:

```
docker run -d --name litespeed -p 7080:7080 -p 80:80 -p 443:443 -it aternus/litespeed:latest
```

Tip, you can get rid of `-p 7080:7080` from the command if you don’t need the WebAdmin access.

Default WebAdmin credentials:

- Username: `admin`
- Password: `litespeed`

Note: The container will auto-apply a 15-day trial license. Please contact LiteSpeed to extend the trial, or apply your
own license, [starting from $0](https://www.litespeedtech.com/pricing).

### Adding a sample page

The server should start running successfully, and you should be able to log into the container.

```
docker exec -it litespeed bash
```

Your default `WORKDIR` should be `/var/www/vhosts/`.

The default document root path is `/var/www/vhosts/localhost/html`.

Create an index file with php information by running:

```
echo '<?php phpinfo();' > localhost/html/index.php
```

Verify it from the browser with a public server IP address on both HTTP and HTTPS.

### Stopping a Container

```
docker stop litespeed
```

Note: substitute `litespeed` with your `container_name` if you chose a custom container name.

## Customization

Sometimes you may want to install additional packages or some other web server or PHP version which is not officially
provided. You can build an image based on the existing image template.

Here’s how:

1. Download the project
2. `cd` into the project directory
3. Edit the Dockerfile if necessary
4. Build using the desired LiteSeed web server and PHP versions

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

If you need a different Docker Hub author/repository, update `BUILDER` and/or `REPO`
in `template/build.sh` before running `--push`.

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
