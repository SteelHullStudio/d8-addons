-- Every player turns the radar on at the start (it is off by default).
return function(B)
    B.at(0, function() for i = 1, B.players do B.press(i, '+d8_radar_toggle') end end)
end
