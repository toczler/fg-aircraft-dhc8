# Multiplayer support for the DHC-8
# Copyright (c) 2019 Ludovic Brenta
#
# This program is free software; you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation; either version 2 of the License, or
# (at your option) any later version.
# 
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
# 
# You should have received a copy of the GNU General Public License along
# with this program; if not, write to the Free Software Foundation, Inc.,
# 51 Franklin Street, Fifth Floor, Boston, MA 02110-1301 USA.

# This file is loaded into fgfs whenever the local fgfs sees a remote
# DHC-8 of any variant.  It aliases generic multiplayer properties into
# the property tree of the remote aircraft (under
# /ai/models/multiplayer[*]) for animations.

# This file runs only in a local DHC-8.

dhc_8_multiplayer.init_local_aircraft();
