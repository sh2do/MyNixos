# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

# Local bump of GURU's kew-4.1.2 (whose Manifest no longer matches the GitHub
# tarball). The 4.4.1 tarball here was checked against nixpkgs' pinned hash
# (sha256-N5N+/k6s4qjsnfaR7xLj73LkN9/KXDEthu7z3sV5bL8=) before the Manifest
# was written.

EAPI=8

inherit toolchain-funcs

DESCRIPTION="kew (/kju:/) is a command-line music player for Linux"
HOMEPAGE="https://github.com/ravachol/kew"
SRC_URI="https://github.com/ravachol/kew/archive/v${PV}.tar.gz -> ${P}.tar.gz"
S="${WORKDIR}/${P}"
LICENSE="GPL-2"
# Bundled programs
LICENSE+=" MIT || ( Unlicense MIT-0 )"
SLOT="0"
KEYWORDS="~amd64"
IUSE="+aac +dbus"

DEPEND="dev-libs/glib:2
	media-gfx/chafa
	media-libs/libogg
	media-libs/libvorbis
	media-libs/opus
	media-libs/opusfile
	media-libs/taglib:=
	sci-libs/fftw:3.0=
	virtual/zlib:=
	aac? ( media-libs/faad2 )"
RDEPEND="${DEPEND}"
BDEPEND="virtual/pkgconfig"

src_prepare() {
	default
	# Keep the user's CFLAGS/LDFLAGS alongside the Makefile's own.
	sed -e "s|^CFLAGS = \$(COMMONFLAGS)\$|& ${CFLAGS}|" \
		-e "s|^CXXFLAGS = \$(COMMONFLAGS) |&${CXXFLAGS} |" \
		-e "s|^LDFLAGS += -logg -lz\$|& ${LDFLAGS}|" \
		-i Makefile || die
}

src_compile() {
	emake CC="$(tc-getCC)" CXX="$(tc-getCXX)" PKG_CONFIG="$(tc-getPKG_CONFIG)" \
		PREFIX="${EPREFIX}"/usr \
		USE_DBUS="$(usex dbus 1 0)" USE_FAAD="$(usex aac 1 0)"
}

src_install() {
	emake DESTDIR="${D}" PREFIX="${EPREFIX}"/usr install
}
