#    This file is part of the DHC-8 Simulation For FlightGear
#
#    DHC-8 Simulation For FlightGear is free software: you can redistribute it and/or modify
#    it under the terms of the GNU General Public License as published by
#    the Free Software Foundation, either version 2 of the License, or
#    (at your option) any later version.
#
#    DHC-8 Simulation For FlightGear is distributed in the hope that it will be useful,
#    but WITHOUT ANY WARRANTY; without even the implied warranty of
#    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
#    GNU General Public License for more details.
#
#    You should have received a copy of the GNU General Public License
#    along with DHC-8 Simulation For FlightGear.  If not, see <http://www.gnu.org/licenses/>.
#
#      Authors: 	Dirk Dittmann (canvas font mapper, adapted from extra500; 20.07.2013)
#			Bea Wolf (adapted to DHC-8)


var canvas = {
	FontMapper : func(family, weight){
		#print(sprintf("Canvas font-mapper %s %s",family,weight));
		if (family =="Liberation Mono"){
			if (weight == "bold"){
				return "LiberationFonts/LiberationMono-Bold.ttf";
			}elsif(weight == "normal"){
				return "LiberationFonts/LiberationMono-Regular.ttf";
			}
		}elsif(family =="Liberation Sans"){
			if (weight == "bold"){
				return "LiberationFonts/LiberationSans-Bold.ttf";
			}elsif(weight == "normal"){
				return "LiberationFonts/LiberationSans-Regular.ttf";
			}
		}
		
	},
};

