# MIT License
#
# Copyright (c) 2026 Kritzel Kratzel.
#
# Permission is hereby granted, free of charge, to any person obtaining a copy of
# this software and associated documentation files (the "Software"), to deal in 
# the Software without restriction, including without limitation the rights to 
# use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of
# the Software, and to permit persons to whom the Software is furnished to do so,
# subject to the following conditions:
#
# The above copyright notice and this permission notice shall be included in all 
# copies or substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
# IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
# FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
# AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
# LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
# SOFTWARE.
#
# ------------------------------------------------------------------------------
# CMake for cliargs
# ------------------------------------------------------------------------------
# Setup with Visual Studio 17 2022 generator for x64
# ------------------------------------------------------------------------------
# Visual Studio is a mutlti-configuration generator
# https://stackoverflow.com/questions/24460486/
#
# Basic instructions for out-of-source build
# ------------------------------------------
# mkdir build && cd build
# cmake .. -G "Visual Studio 17 2022" -A x64
# cmake --build . --config Release
# cmake --install . --config Release
# 
# Available architectures (-A ...) are: Win32, x64, ARM, ARM64
#
# Note: As cliargs does not comprise any files to be compiled and linked (just
# files to be installed properly) the mention of architecture or config is
# somewhat arbitrary. The only thing to build is the documentation.

# ------------------------------------------------------------------------------
# General definitions
cmake_minimum_required(VERSION 3.23 FATAL_ERROR)

# ------------------------------------------------------------------------------
# find liblua installation and version info
if(NOT LUA_HINTS)
  if(WIN32)
    set(LUA_HINTS "c:/Apps")
  endif()
endif()
find_package(liblua REQUIRED HINTS ${LUA_HINTS})
if(liblua_FOUND)
  message(STATUS "liblua version        : ${liblua_VERSION}")
  message(STATUS "liblua install prefix : ${LIBLUA_INSTALLDIR}")
  message(STATUS "liblua include dir    : ${LIBLUA_INCLUDEDIR}")
  message(STATUS "liblua lib dir        : ${LIBLUA_LIBDIR}")
else()
  message(FATAL_ERROR "Unable to find liblua version ${liblua_VERSION}.")
endif()
# Note: liblua_VERSION is set by find_package() directly. LIBLUA_INSTALLDIR,
# LIBLUA_INCLUDEDIR and LIBLUA_LIBDIR are set by libluaConfigVersion.cmake in
# <prefix>/share/cmake/liblua.

# ------------------------------------------------------------------------------
# Installation prefix directory - automatically set from find_package()
# Needs to be defined before project definition statement - for whatever reason
if(NOT CMAKE_INSTALL_PREFIX)
  set(CMAKE_INSTALL_PREFIX ${LIBLUA_INSTALLDIR})
endif()

# ------------------------------------------------------------------------------
# Project defintion
project(cliargs)

# ------------------------------------------------------------------------------
# Other settings
set(CMAKE_VERBOSE_MAKEFILE OFF)

# ------------------------------------------------------------------------------
# Setup GNU-alike installatin directories
include (GNUInstallDirs)
set(INSTALL_BINDIR
  ${CMAKE_INSTALL_BINDIR} CACHE PATH "Installation directory for executables")
set(INSTALL_DOCDIR
  ${CMAKE_INSTALL_DOCDIR} CACHE PATH "Installation directory for documentation")
set(INSTALL_DATAROOTDIR
  ${CMAKE_INSTALL_DATAROOTDIR} CACHE PATH "Installation directory for data")
# Lua-specific installation dirs
set(INSTALL_TOP_LDIR
  ${INSTALL_DATAROOTDIR}/lua/${liblua_VERSION_MAJOR}.${liblua_VERSION_MINOR})

# ------------------------------------------------------------------------------
# Documentation (Pandoc)
# cliargs.html = doc/oneluapro/cliargs.md.in + the comments of the functions in
# src. The filter doc/oneluapro/cliargs.lua joins them and compares the page with
# the source code.
find_program(PANDOC_EXECUTABLE pandoc DOC "Path to pandoc executable")
if(NOT PANDOC_EXECUTABLE)
  message(FATAL_ERROR "Pandoc not found, it is needed to create cliargs.html.")
endif()
# version number in the documentation, from src/cliargs.lua
file(STRINGS src/cliargs.lua _line REGEX "^cli\\.VERSION = ")
if(NOT _line MATCHES "\"([0-9.]+)\"")
  message(FATAL_ERROR "No cli.VERSION in src/cliargs.lua.")
endif()
set(CLIARGS_VERSION "${CMAKE_MATCH_1}")
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS src/cliargs.lua)
message(STATUS "cliargs version       : ${CLIARGS_VERSION}")
set(DOC_SOURCE "${PROJECT_BINARY_DIR}/cliargs.md")
configure_file(doc/oneluapro/cliargs.md.in "${DOC_SOURCE}" @ONLY)
set(DOC_HTML "${PROJECT_BINARY_DIR}/cliargs.html")
file(GLOB DOC_EXAMPLES CONFIGURE_DEPENDS examples/*.lua)
add_custom_command(
  OUTPUT "${DOC_HTML}"
  COMMAND ${PANDOC_EXECUTABLE} "${DOC_SOURCE}"
  -f gfm -t html5 -s --metadata title=lua_cliargs --metadata lang=en
  --metadata src=src
  --lua-filter doc/oneluapro/cliargs.lua --toc --toc-depth=2
  --embed-resources --css doc/oneluapro/cliargs.css -o "${DOC_HTML}"
  DEPENDS "${DOC_SOURCE}" src/cliargs.lua src/cliargs/core.lua
  doc/oneluapro/cliargs.lua doc/oneluapro/cliargs.css ${DOC_EXAMPLES}
  WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
  COMMENT "Converting cliargs.md to cliargs.html"
  VERBATIM
)
add_custom_target(cliargs_doc ALL DEPENDS "${DOC_HTML}")

# ------------------------------------------------------------------------------
# Install cliargs files and docs
install(FILES src/cliargs.lua DESTINATION ${INSTALL_TOP_LDIR})
install(DIRECTORY src/cliargs DESTINATION ${INSTALL_TOP_LDIR})
install(FILES "${DOC_HTML}" DESTINATION ${INSTALL_DOCDIR})
install(DIRECTORY examples DESTINATION ${INSTALL_DOCDIR})
