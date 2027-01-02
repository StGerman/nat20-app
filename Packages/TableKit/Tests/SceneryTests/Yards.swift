import Foundation
import Testing

@testable import Seat

/// The mill's yard in small, as the table would send it: a house, a hedge that runs to the edge, a wood
/// pile, a gate's leaf and a cut-out, with a road and a race that run off.
enum Yards {
<<<<<<< HEAD
    static func small(_ land: String = "meadow") throws -> Wire.SeatModel {
=======
    static func small(_ land: String = "meadow", road: String = "south") throws -> Wire.SeatModel {
>>>>>>> app/rooms-in-their-own-dark
        let text = """
            {"frame_ft":{"west_ft":-55,"east_ft":52.5,"south_ft":-18,"north_ft":62.5},"ground":"ground/w/yard.webp",
             "solids":[
              {"shape":"house","footprint_ft":[[-31,45],[20,45],[20,60],[-31,60]],"wall_ft":9.6,"ridge_ft":16.5,
               "roof":"roof","walls":"wall","gable":"wall"},
              {"shape":"line","points_ft":[[-55,-9],[-36,-9]],"height_ft":4.6,"thick_ft":2.8,"skin":"hedge"},
              {"shape":"box","footprint_ft":[[-29,33],[-21,33],[-21,36],[-29,36]],"height_ft":4,"skin":"planks"},
              {"shape":"board","from_ft":[-5,0],"to_ft":[5,0],"base_ft":0.3,"height_ft":3.6,"thick_ft":0.3,"skin":"planks"},
              {"shape":"board","from_ft":[-41,37],"to_ft":[-41,52],"base_ft":0,"height_ft":15,"thick_ft":0,"skin":"wheel"}],
             "skins":{"roof":{"art":"skins/w/roof.webp","span_ft":20,"cut":false},"wall":{"art":"skins/w/wall.webp","cut":false},
              "hedge":{"art":"skins/w/hedge.webp","span_ft":17,"cut":true},"planks":{"art":"skins/w/planks.webp","span_ft":3,"cut":false},
              "wheel":{"art":"skins/w/wheel.webp","cut":true}},
             "lamps":[{"at_ft":{"x_ft":0,"y_ft":43,"z_ft":7},"reach_ft":30}],
<<<<<<< HEAD
             "around":{"land":"\(land)","runs":[{"kind":"road","edge":"south","from_ft":-5,"to_ft":5},
=======
             "around":{"land":"\(land)","runs":[{"kind":"road","edge":"\(road)","from_ft":-5,"to_ft":5},
>>>>>>> app/rooms-in-their-own-dark
              {"kind":"water","edge":"north","from_ft":-45,"to_ft":-37}]}}
            """
        return try JSONDecoder().decode(Wire.SeatModel.self, from: Data(text.utf8))
    }
}
