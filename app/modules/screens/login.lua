local State = require("modules.state")
local UI = State.UI
local Authentication = State.modules.Authentication
local Config = State.modules.config
local LoginScreen = State.modules.LoginScreen
local Components = State.modules.Components
local Input = State.modules.Input
local Layout = State.modules.Layout
local Text = State.modules.Text

-- Login screen eye toggle: slashed eye = password hidden (default),
-- open eye = plain text for the next entry. The firmware keyboard is
-- modal with no built-in show option, so the toggle lives here,
-- above the status band / page strip / nav bar. One layout function
-- feeds both drawing and tap hit-testing.
function LoginScreen.login_layout()
  return { toggle = { x = Config.SIDE, y = Layout.list_bottom() - 80, w = 320, h = 66 } }
end

function LoginScreen.draw_login_toggle(gg)
  local b = LoginScreen.login_layout().toggle
  local cy = b.y + math.floor(b.h / 2)
  Components.draw_eye(gg, b.x + 20, cy, not UI.show_password)
  local label = UI.show_password and 'Hide password' or 'Show password'
  gg:text(b.x + 52, cy - math.floor(Text.line_height('medium') / 2), label,
    { font = Text.font('medium') })
end

function LoginScreen.draw(gg)
  Components.draw_body(gg, 'Log in with your J-Novel Club account to browse '
    .. 'your series, preview and download temporary parts. '
    .. 'Only a login token is kept on the card, never your password.')
  LoginScreen.draw_login_toggle(gg)
end

function LoginScreen.ask_login()
  ctx.input:text({ title = 'J-Novel Club email or username', text = State.username or '', max_bytes = 128 },
    function(c, login)
      if type(login) ~= 'string' or not login:match('%S') then Input.refresh(); return end
      login = login:gsub('^%s+', ''):gsub('%s+$', '')
      local show = UI.show_password and true or false
      ctx.input:text({ title = show and 'Password' or 'Password (hidden)',
          text = '', max_bytes = 128, secret = not show },
        function(c2, password)
          UI.show_password = nil  -- one entry only; back to hidden
          if type(password) == 'string' and password ~= '' then
            Authentication.do_login(login, password)
          end
          Input.refresh()
        end)
      Input.refresh()
    end)
end

function LoginScreen.tap(x, y)
  local b = LoginScreen.login_layout().toggle
  if x >= b.x and x < b.x + b.w and y >= b.y and y < b.y + b.h then
    UI.show_password = not UI.show_password or nil
    State.status = nil
  end
end

return LoginScreen
