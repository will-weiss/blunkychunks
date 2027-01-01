--- The slice of the LOVE 11.4 API this game uses, declared so `tl check` can
--- type the callbacks and drawing calls. Extend as the game grows.

global record love
   record Font
      userdata
      getHeight: function(Font): number
      getWidth: function(Font, string): number
   end

   record Joystick
      userdata
      getID: function(Joystick): integer
      getName: function(Joystick): string
      isGamepad: function(Joystick): boolean
   end

   record joystick
      getJoysticks: function(): {Joystick}
   end

   record graphics
      setBackgroundColor: function(number, number, number, ?number)
      setColor: function(number, number, number, ?number)
      setLineWidth: function(number)
      setLineJoin: function(string)
      polygon: function(string, ...: number)
      line: function(...: number)
      rectangle: function(string, number, number, number, number, ?number, ?number)
      circle: function(string, number, number, number)
      print: function(string, number, number, ?number, ?number, ?number)
      printf: function(string, number, number, number, ?string, ?number, ?number, ?number)
      newFont: function(number): Font
      setFont: function(Font)
      getWidth: function(): number
      getHeight: function(): number
      push: function()
      pop: function()
      translate: function(number, number)
      rotate: function(number)
      captureScreenshot: function(string)
   end

   record event
      quit: function(?integer)
   end

   record timer
      getTime: function(): number
   end

   record ConfWindow
      title: string
      width: integer
      height: integer
      vsync: integer
      resizable: boolean
      highdpi: boolean
   end

   record ConfModules
      audio: boolean
      graphics: boolean
      image: boolean
      joystick: boolean
      keyboard: boolean
      mouse: boolean
      sound: boolean
      touch: boolean
      video: boolean
      window: boolean
   end

   record Conf
      identity: string
      version: string
      console: boolean
      window: ConfWindow
      modules: ConfModules
   end

   conf: function(Conf)
   load: function({string})
   update: function(number)
   draw: function()
   keypressed: function(string)
   textinput: function(string)
   quit: function(): boolean
   keyreleased: function(string)
   mousemoved: function(number, number)
   mousepressed: function(number, number, integer)
   wheelmoved: function(number, number)
   gamepadpressed: function(Joystick, string)
   gamepadreleased: function(Joystick, string)
   gamepadaxis: function(Joystick, string, number)
   joystickadded: function(Joystick)
   joystickremoved: function(Joystick)
end
