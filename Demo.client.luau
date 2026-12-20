-- StarterPlayerScripts / LocalScript
local Ruby = require(game:GetService("ReplicatedStorage"):WaitForChild("Furigana"))
local gui = Instance.new("ScreenGui")
gui.Name = "FuriganaExample"
gui.ResetOnSpawn = false
gui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
local card = Instance.new("TextButton")
card.Size = UDim2.new(.9, 0, 0, 144)
local limit = Instance.new("UISizeConstraint")
limit.MaxSize = Vector2.new(600, 144)
limit.Parent = card
card.AnchorPoint = Vector2.new(.5,.5)
card.Position = UDim2.fromScale(.5,.5)
card.BackgroundColor3 = Color3.fromRGB(20,36,55)
card.TextColor3 = Color3.fromRGB(255,247,215)
card.TextSize = 24
card.TextWrapped = true
card.Parent = gui
Instance.new("UICorner", card)
local lines = {
    "星（ほし）を探（さが）しに行（い）こう！\nタップで次（つぎ）へ",
    "森(もり)をぬけると、海（うみ）が見（み）えた。",
    "タップでもういちど",
}
local i = 1
card.Text = lines[i]
Ruby.bind(card, true, false)
card.Activated:Connect(function()
    i = i % #lines + 1
    card.Text = lines[i]
end)
