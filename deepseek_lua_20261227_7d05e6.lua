--[[
    Brookhaven RP — Sao chép Avatar qua khu chỉnh sửa Avatar
    Giao diện: Xem trước 3D, Hồ sơ Roblox, Món đồ, Dòng thời gian (Hoàn tác / Tùy chỉnh / Khôi phục)
    Cơ chế áp dụng:
      1. Lấy HumanoidDescription từ username / UserId.
      2. Mở khu "Trình chỉnh sửa Avatar" của Brookhaven.
      3. Đồng bộ Shirt / Pants / T-Shirt / Phụ kiện vào bảng chỉnh sửa Brookhaven (nếu có)
         + áp dụng trực tiếp HumanoidDescription lên nhân vật và kích hoạt nút Áp dụng của Brookhaven.
]]

local Players = game:GetService("Players")
local InsertService = game:GetService("InsertService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- Xóa GUI cũ nếu tồn tại
for _, name in ipairs({"BrookhavenAvatarCopier", "BrookhavenOutfitLoader"}) do
    local old = PlayerGui:FindFirstChild(name)
    if old then old:Destroy() end
end

---------------------------------------------------------------------------
-- TRẠNG THÁI HỆ THỐNG
---------------------------------------------------------------------------
local State = {
    selectedUserId = nil,
    selectedUsername = nil,
    selectedDisplayName = nil,
    currentDesc = nil,
    currentModel = nil,
    cameraYaw = 0,
    cameraPitch = 0,
    cameraDistance = 6.5,
    dragging = false,
    lastInput = Vector2.zero,
    favorites = {},
    timeline = {},
    timelineIndex = 0,
    itemsVisible = false,
    panelVisible = true,
}

---------------------------------------------------------------------------
-- HÀM TIỆN ÍCH
---------------------------------------------------------------------------
local function applyCorner(instance, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 10)
    c.Parent = instance
    return c
end

local function applyStroke(instance, color, thickness, transparency)
    local s = Instance.new("UIStroke")
    s.Color = color or Color3.fromRGB(70, 60, 105)
    s.Thickness = thickness or 1
    s.Transparency = transparency or 0.4
    s.Parent = instance
    return s
end

local function snapshotCharacter()
    local char = LocalPlayer.Character
    if not char then return nil end
    local humanoid = char:FindFirstChildOfClass("Humanoid")
    if not humanoid then return nil end

    local success, desc = pcall(function()
        return humanoid:GetAppliedDescription()
    end)
    if not success or not desc then return nil end

    local copy = Instance.fromExisting(desc)
    copy.Parent = nil
    return copy
end

local function cloneDescription(desc)
    if not desc then return nil end
    local c = Instance.fromExisting(desc)
    c.Parent = nil
    return c
end

---------------------------------------------------------------------------
-- GIAO DIỆN CHÍNH (THEO MẪU ẢNH)
---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "BrookhavenAvatarCopier"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = PlayerGui

-- Nút mở lại GUI khi thu nhỏ
local reopenBtn = Instance.new("TextButton")
reopenBtn.Name = "ReopenBtn"
reopenBtn.Size = UDim2.new(0, 44, 0, 44)
reopenBtn.Position = UDim2.new(0, 16, 0.5, -22)
reopenBtn.BackgroundColor3 = Color3.fromRGB(32, 26, 50)
reopenBtn.Text = "👤"
reopenBtn.TextSize = 22
reopenBtn.TextColor3 = Color3.fromRGB(210, 190, 255)
reopenBtn.Visible = false
reopenBtn.Parent = gui
applyCorner(reopenBtn, 12)
applyStroke(reopenBtn, Color3.fromRGB(115, 90, 190), 1.5, 0.2)

local mainFrame = Instance.new("Frame")
mainFrame.Name = "MainFrame"
mainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
mainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
mainFrame.Size = UDim2.new(0, 560, 0, 470)
mainFrame.BackgroundColor3 = Color3.fromRGB(19, 17, 28)
mainFrame.BorderSizePixel = 0
mainFrame.Active = true
mainFrame.Parent = gui
applyCorner(mainFrame, 16)
applyStroke(mainFrame, Color3.fromRGB(58, 49, 92), 1.2, 0.25)

-- Thanh kéo cửa sổ
local dragArea = Instance.new("Frame")
dragArea.Size = UDim2.new(1, 0, 0, 54)
dragArea.BackgroundTransparency = 1
dragArea.Parent = mainFrame

local function makeWindowDraggable(frame, handle)
    local dragging, startPos, startInput = false, nil, nil
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            startPos = frame.Position
            startInput = input.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - startInput
            frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end
makeWindowDraggable(mainFrame, dragArea)

-- Header
local menuIcon = Instance.new("TextButton")
menuIcon.Size = UDim2.new(0, 34, 0, 34)
menuIcon.Position = UDim2.new(0, 12, 0, 10)
menuIcon.BackgroundColor3 = Color3.fromRGB(30, 26, 44)
menuIcon.Text = "☰"
menuIcon.TextColor3 = Color3.fromRGB(185, 175, 220)
menuIcon.TextSize = 16
menuIcon.Font = Enum.Font.GothamBold
menuIcon.Parent = mainFrame
applyCorner(menuIcon, 10)

local userBadge = Instance.new("Frame")
userBadge.Size = UDim2.new(0, 34, 0, 34)
userBadge.Position = UDim2.new(0, 52, 0, 10)
userBadge.BackgroundColor3 = Color3.fromRGB(76, 56, 138)
userBadge.Parent = mainFrame
applyCorner(userBadge, 10)

local userBadgeIcon = Instance.new("TextLabel")
userBadgeIcon.Size = UDim2.new(1, 0, 1, 0)
userBadgeIcon.BackgroundTransparency = 1
userBadgeIcon.Text = "👤"
userBadgeIcon.TextSize = 16
userBadgeIcon.TextColor3 = Color3.fromRGB(230, 220, 255)
userBadgeIcon.Parent = userBadge

local titleLbl = Instance.new("TextLabel")
titleLbl.Position = UDim2.new(0, 96, 0, 7)
titleLbl.Size = UDim2.new(0, 220, 0, 20)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "Sao chép Avatar"
titleLbl.TextColor3 = Color3.fromRGB(245, 242, 255)
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = 15
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Parent = mainFrame

local subTitleLbl = Instance.new("TextLabel")
subTitleLbl.Position = UDim2.new(0, 96, 0, 26)
subTitleLbl.Size = UDim2.new(0, 260, 0, 18)
subTitleLbl.BackgroundTransparency = 1
subTitleLbl.Text = "Tìm, xem trước và mặc mọi avatar"
subTitleLbl.TextColor3 = Color3.fromRGB(145, 138, 175)
subTitleLbl.Font = Enum.Font.Gotham
subTitleLbl.TextSize = 11
subTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
subTitleLbl.Parent = mainFrame

-- Nút điều khiển góc phải header
local topBtnContainer = Instance.new("Frame")
topBtnContainer.Position = UDim2.new(1, -150, 0, 10)
topBtnContainer.Size = UDim2.new(0, 138, 0, 34)
topBtnContainer.BackgroundTransparency = 1
topBtnContainer.Parent = mainFrame

local function createTopButton(text, offsetX, callback)
    local b = Instance.new("TextButton")
    b.Position = UDim2.new(0, offsetX, 0, 0)
    b.Size = UDim2.new(0, 32, 0, 32)
    b.BackgroundColor3 = Color3.fromRGB(29, 25, 43)
    b.Text = text
    b.TextColor3 = Color3.fromRGB(195, 188, 225)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 13
    b.Parent = topBtnContainer
    applyCorner(b, 9)
    b.MouseButton1Click:Connect(callback)
    return b
end

createTopButton("🔍", 0, function()
    searchBox:CaptureFocus()
end)
createTopButton("—", 36, function()
    mainFrame.Visible = false
    reopenBtn.Visible = true
end)
createTopButton("⛶", 72, function()
    if mainFrame.Size.X.Offset < 600 then
        mainFrame.Size = UDim2.new(0, 680, 0, 520)
    else
        mainFrame.Size = UDim2.new(0, 560, 0, 470)
    end
end)
createTopButton("✕", 108, function()
    gui:Destroy()
end)

reopenBtn.MouseButton1Click:Connect(function()
    mainFrame.Visible = true
    reopenBtn.Visible = false
end)

-- Mô tả hướng dẫn
local guideLbl = Instance.new("TextLabel")
guideLbl.Position = UDim2.new(0, 16, 0, 54)
guideLbl.Size = UDim2.new(1, -32, 0, 20)
guideLbl.BackgroundTransparency = 1
guideLbl.Text = "Nhập tên người dùng hoặc ID, xem trước avatar dạng 3D, rồi tải qua khu chỉnh sửa của Brookhaven."
guideLbl.TextColor3 = Color3.fromRGB(155, 148, 185)
guideLbl.Font = Enum.Font.Gotham
guideLbl.TextSize = 11
guideLbl.TextXAlignment = Enum.TextXAlignment.Left
guideLbl.Parent = mainFrame

-- Thanh tìm kiếm
local searchBar = Instance.new("Frame")
searchBar.Position = UDim2.new(0, 16, 0, 80)
searchBar.Size = UDim2.new(1, -32, 0, 42)
searchBar.BackgroundColor3 = Color3.fromRGB(26, 23, 38)
searchBar.Parent = mainFrame
applyCorner(searchBar, 12)
applyStroke(searchBar, Color3.fromRGB(68, 58, 105), 1, 0.3)

local searchIcon = Instance.new("TextLabel")
searchIcon.Size = UDim2.new(0, 36, 1, 0)
searchIcon.BackgroundTransparency = 1
searchIcon.Text = "🔍"
searchIcon.TextSize = 14
searchIcon.TextColor3 = Color3.fromRGB(165, 158, 198)
searchIcon.Parent = searchBar

local searchBox = Instance.new("TextBox")
searchBox.Position = UDim2.new(0, 38, 0, 0)
searchBox.Size = UDim2.new(1, -84, 1, 0)
searchBox.BackgroundTransparency = 1
searchBox.PlaceholderText = "Nhập tên người dùng hoặc ID"
searchBox.PlaceholderColor3 = Color3.fromRGB(120, 114, 150)
searchBox.Text = ""
searchBox.TextColor3 = Color3.fromRGB(245, 242, 255)
searchBox.Font = Enum.Font.Gotham
searchBox.TextSize = 13
searchBox.TextXAlignment = Enum.TextXAlignment.Left
searchBox.ClearTextOnFocus = false
searchBox.Parent = searchBar

local searchGoBtn = Instance.new("TextButton")
searchGoBtn.Position = UDim2.new(1, -38, 0, 4)
searchGoBtn.Size = UDim2.new(0, 34, 0, 34)
searchGoBtn.BackgroundColor3 = Color3.fromRGB(78, 58, 145)
searchGoBtn.Text = "→"
searchGoBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
searchGoBtn.Font = Enum.Font.GothamBold
searchGoBtn.TextSize = 16
searchGoBtn.Parent = searchBar
applyCorner(searchGoBtn, 9)

---------------------------------------------------------------------------
-- KHU VỰC XEM TRƯỚC 3D (BÊN TRÁI)
---------------------------------------------------------------------------
local previewPanel = Instance.new("Frame")
previewPanel.Position = UDim2.new(0, 16, 0, 132)
previewPanel.Size = UDim2.new(0.48, -10, 0, 205)
previewPanel.BackgroundColor3 = Color3.fromRGB(14, 13, 21)
previewPanel.Parent = mainFrame
applyCorner(previewPanel, 14)
applyStroke(previewPanel, Color3.fromRGB(52, 44, 82), 1, 0.35)

local previewTitle = Instance.new("TextLabel")
previewTitle.Position = UDim2.new(0, 12, 0, 8)
previewTitle.Size = UDim2.new(0, 140, 0, 18)
previewTitle.BackgroundTransparency = 1
previewTitle.Text = "XEM TRƯỚC 3D"
previewTitle.TextColor3 = Color3.fromRGB(150, 142, 188)
previewTitle.Font = Enum.Font.GothamBold
previewTitle.TextSize = 10
previewTitle.TextXAlignment = Enum.TextXAlignment.Left
previewTitle.Parent = previewPanel

local viewport = Instance.new("ViewportFrame")
viewport.Position = UDim2.new(0, 8, 0, 28)
viewport.Size = UDim2.new(1, -16, 1, -78)
viewport.BackgroundColor3 = Color3.fromRGB(18, 16, 28)
viewport.BorderSizePixel = 0
viewport.Ambient = Color3.fromRGB(190, 185, 210)
viewport.LightColor = Color3.fromRGB(255, 250, 240)
viewport.LightDirection = Vector3.new(-0.4, -0.8, -0.6)
viewport.Parent = previewPanel
applyCorner(viewport, 10)

local vpPlaceholder = Instance.new("TextLabel")
vpPlaceholder.Size = UDim2.new(1, -20, 1, -20)
vpPlaceholder.Position = UDim2.new(0, 10, 0, 10)
vpPlaceholder.BackgroundTransparency = 1
vpPlaceholder.Text = "👤\n\nTìm một tên người dùng ở trên để xem\ntrước avatar tại đây."
vpPlaceholder.TextColor3 = Color3.fromRGB(130, 124, 165)
vpPlaceholder.Font = Enum.Font.Gotham
vpPlaceholder.TextSize = 11
vpPlaceholder.TextWrapped = true
vpPlaceholder.Parent = viewport

local worldModel = Instance.new("WorldModel")
worldModel.Parent = viewport

local vpCamera = Instance.new("Camera")
vpCamera.FieldOfView = 36
vpCamera.Parent = viewport
viewport.CurrentCamera = vpCamera

-- Nút điều khiển dưới khung 3D
local minusBtn = Instance.new("TextButton")
minusBtn.Position = UDim2.new(0, 12, 1, -34)
minusBtn.Size = UDim2.new(0, 30, 0, 26)
minusBtn.BackgroundColor3 = Color3.fromRGB(28, 24, 42)
minusBtn.Text = "−"
minusBtn.TextColor3 = Color3.fromRGB(220, 210, 255)
minusBtn.Font = Enum.Font.GothamBold
minusBtn.TextSize = 15
minusBtn.Parent = previewPanel
applyCorner(minusBtn, 8)

local plusBtn = Instance.new("TextButton")
plusBtn.Position = UDim2.new(0, 48, 1, -34)
plusBtn.Size = UDim2.new(0, 30, 0, 26)
plusBtn.BackgroundColor3 = Color3.fromRGB(28, 24, 42)
plusBtn.Text = "+"
plusBtn.TextColor3 = Color3.fromRGB(220, 210, 255)
plusBtn.Font = Enum.Font.GothamBold
plusBtn.TextSize = 15
plusBtn.Parent = previewPanel
applyCorner(plusBtn, 8)

local rotateHint = Instance.new("TextLabel")
rotateHint.Position = UDim2.new(0, 86, 1, -34)
rotateHint.Size = UDim2.new(0, 95, 0, 26)
rotateHint.BackgroundColor3 = Color3.fromRGB(25, 22, 37)
rotateHint.Text = "🔄 Kéo để xoay"
rotateHint.TextColor3 = Color3.fromRGB(160, 152, 192)
rotateHint.Font = Enum.Font.Gotham
rotateHint.TextSize = 10
rotateHint.Parent = previewPanel
applyCorner(rotateHint, 8)

local itemsBtn = Instance.new("TextButton")
itemsBtn.Position = UDim2.new(1, -78, 1, -34)
itemsBtn.Size = UDim2.new(0, 66, 0, 26)
itemsBtn.BackgroundColor3 = Color3.fromRGB(34, 28, 52)
itemsBtn.Text = "👕 Món đồ"
itemsBtn.TextColor3 = Color3.fromRGB(215, 205, 250)
itemsBtn.Font = Enum.Font.GothamBold
itemsBtn.TextSize = 10
itemsBtn.Parent = previewPanel
applyCorner(itemsBtn, 8)

-- Bảng danh sách món đồ (ẩn/hiện khi bấm Món đồ)
local itemsPopup = Instance.new("Frame")
itemsPopup.Position = UDim2.new(0.48, -10, 0, 144)
itemsPopup.Size = UDim2.new(0, 190, 0, 185)
itemsPopup.BackgroundColor3 = Color3.fromRGB(24, 21, 35)
itemsPopup.Visible = false
itemsPopup.ZIndex = 5
itemsPopup.Parent = mainFrame
applyCorner(itemsPopup, 12)
applyStroke(itemsPopup, Color3.fromRGB(96, 76, 160), 1.2, 0.2)

local itemsHeader = Instance.new("TextLabel")
itemsHeader.Size = UDim2.new(1, -16, 0, 28)
itemsHeader.Position = UDim2.new(0, 8, 0, 4)
itemsHeader.BackgroundTransparency = 1
itemsHeader.Text = "Món đồ trong avatar"
itemsHeader.TextColor3 = Color3.fromRGB(235, 225, 255)
itemsHeader.Font = Enum.Font.GothamBold
itemsHeader.TextSize = 12
itemsHeader.TextXAlignment = Enum.TextXAlignment.Left
itemsHeader.ZIndex = 6
itemsHeader.Parent = itemsPopup

local itemsList = Instance.new("TextLabel")
itemsList.Size = UDim2.new(1, -16, 1, -38)
itemsList.Position = UDim2.new(0, 8, 0, 32)
itemsList.BackgroundTransparency = 1
itemsList.Text = "Chưa chọn avatar."
itemsList.TextColor3 = Color3.fromRGB(175, 168, 205)
itemsList.Font = Enum.Font.Gotham
itemsList.TextSize = 10
itemsList.TextWrapped = true
itemsList.TextYAlignment = Enum.TextYAlignment.Top
itemsList.TextXAlignment = Enum.TextXAlignment.Left
itemsList.ZIndex = 6
itemsList.Parent = itemsPopup

itemsBtn.MouseButton1Click:Connect(function()
    State.itemsVisible = not State.itemsVisible
    itemsPopup.Visible = State.itemsVisible
end)

---------------------------------------------------------------------------
-- HỒ SƠ ROBLOX & ÁP DỤNG (BÊN PHẢI)
---------------------------------------------------------------------------
local profilePanel = Instance.new("Frame")
profilePanel.Position = UDim2.new(0.52, 2, 0, 132)
profilePanel.Size = UDim2.new(0.48, -18, 0, 205)
profilePanel.BackgroundColor3 = Color3.fromRGB(23, 20, 35)
profilePanel.Parent = mainFrame
applyCorner(profilePanel, 14)
applyStroke(profilePanel, Color3.fromRGB(62, 52, 98), 1, 0.35)

local avatarThumb = Instance.new("ImageLabel")
avatarThumb.Position = UDim2.new(0, 12, 0, 12)
avatarThumb.Size = UDim2.new(0, 50, 0, 50)
avatarThumb.BackgroundColor3 = Color3.fromRGB(16, 14, 24)
avatarThumb.Image = ""
avatarThumb.ScaleType = Enum.ScaleType.Fit
avatarThumb.Parent = profilePanel
applyCorner(avatarThumb, 10)
applyStroke(avatarThumb, Color3.fromRGB(78, 64, 128), 1, 0.3)

local profileTag = Instance.new("TextLabel")
profileTag.Position = UDim2.new(0, 72, 0, 18)
profileTag.Size = UDim2.new(1, -80, 0, 16)
profileTag.BackgroundTransparency = 1
profileTag.Text = "HỒ SƠ ROBLOX"
profileTag.TextColor3 = Color3.fromRGB(155, 146, 198)
profileTag.Font = Enum.Font.GothamBold
profileTag.TextSize = 10
profileTag.TextXAlignment = Enum.TextXAlignment.Left
profileTag.Parent = profilePanel

local profileName = Instance.new("TextLabel")
profileName.Position = UDim2.new(0, 14, 0, 68)
profileName.Size = UDim2.new(1, -28, 0, 24)
profileName.BackgroundTransparency = 1
profileName.Text = "Chưa chọn hồ sơ nào"
profileName.TextColor3 = Color3.fromRGB(248, 245, 255)
profileName.Font = Enum.Font.GothamBold
profileName.TextSize = 15
profileName.TextXAlignment = Enum.TextXAlignment.Left
profileName.Parent = profilePanel

local profileSub = Instance.new("TextLabel")
profileSub.Position = UDim2.new(0, 14, 0, 94)
profileSub.Size = UDim2.new(1, -28, 0, 34)
profileSub.BackgroundTransparency = 1
profileSub.Text = "Tìm theo tên người dùng hoặc ID.\nXem trước không làm thay đổi nhân vật."
profileSub.TextColor3 = Color3.fromRGB(148, 140, 182)
profileSub.Font = Enum.Font.Gotham
profileSub.TextSize = 10
profileSub.TextWrapped = true
profileSub.TextXAlignment = Enum.TextXAlignment.Left
profileSub.TextYAlignment = Enum.TextYAlignment.Top
profileSub.Parent = profilePanel

local applyBtn = Instance.new("TextButton")
applyBtn.Position = UDim2.new(0, 14, 0, 134)
applyBtn.Size = UDim2.new(1, -28, 0, 34)
applyBtn.BackgroundColor3 = Color3.fromRGB(95, 76, 165)
applyBtn.Text = "✓ Áp dụng avatar (Brookhaven)"
applyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
applyBtn.Font = Enum.Font.GothamBold
applyBtn.TextSize = 12
applyBtn.AutoButtonColor = true
applyBtn.Parent = profilePanel
applyCorner(applyBtn, 10)

local favBtn = Instance.new("TextButton")
favBtn.Position = UDim2.new(0, 14, 1, -34)
favBtn.Size = UDim2.new(0.58, -18, 0, 26)
favBtn.BackgroundColor3 = Color3.fromRGB(31, 27, 46)
favBtn.Text = "☆ Thêm yêu thích"
favBtn.TextColor3 = Color3.fromRGB(198, 190, 230)
favBtn.Font = Enum.Font.Gotham
favBtn.TextSize = 11
favBtn.Parent = profilePanel
applyCorner(favBtn, 8)

local infoBtn = Instance.new("TextButton")
infoBtn.Position = UDim2.new(0.58, 0, 1, -34)
infoBtn.Size = UDim2.new(0.42, -14, 0, 26)
infoBtn.BackgroundColor3 = Color3.fromRGB(31, 27, 46)
infoBtn.Text = "👤 ID"
infoBtn.TextColor3 = Color3.fromRGB(198, 190, 230)
infoBtn.Font = Enum.Font.Gotham
infoBtn.TextSize = 11
infoBtn.Parent = profilePanel
applyCorner(infoBtn, 8)

---------------------------------------------------------------------------
-- DÒNG THỜI GIAN (DƯỚI CÙNG)
---------------------------------------------------------------------------
local timelinePanel = Instance.new("Frame")
timelinePanel.Position = UDim2.new(0, 16, 0, 346)
timelinePanel.Size = UDim2.new(1, -32, 0, 92)
timelinePanel.BackgroundColor3 = Color3.fromRGB(17, 15, 25)
timelinePanel.Parent = mainFrame
applyCorner(timelinePanel, 14)
applyStroke(timelinePanel, Color3.fromRGB(52, 44, 82), 1, 0.35)

local tlTitle = Instance.new("TextLabel")
tlTitle.Position = UDim2.new(0, 12, 0, 7)
tlTitle.Size = UDim2.new(0, 140, 0, 18)
tlTitle.BackgroundTransparency = 1
tlTitle.Text = "🕘 Dòng thời gian"
tlTitle.TextColor3 = Color3.fromRGB(215, 208, 245)
tlTitle.Font = Enum.Font.GothamBold
tlTitle.TextSize = 11
tlTitle.TextXAlignment = Enum.TextXAlignment.Left
tlTitle.Parent = timelinePanel

local tlStatus = Instance.new("TextLabel")
tlStatus.Position = UDim2.new(1, -180, 0, 7)
tlStatus.Size = UDim2.new(0, 168, 0, 18)
tlStatus.BackgroundTransparency = 1
tlStatus.Text = "Chưa có thay đổi nào"
tlStatus.TextColor3 = Color3.fromRGB(140, 133, 175)
tlStatus.Font = Enum.Font.Gotham
tlStatus.TextSize = 10
tlStatus.TextXAlignment = Enum.TextXAlignment.Right
tlStatus.Parent = timelinePanel

local slotThumb = Instance.new("Frame")
slotThumb.Position = UDim2.new(0, 12, 0, 28)
slotThumb.Size = UDim2.new(0, 40, 0, 40)
slotThumb.BackgroundColor3 = Color3.fromRGB(28, 24, 42)
slotThumb.Parent = timelinePanel
applyCorner(slotThumb, 10)
applyStroke(slotThumb, Color3.fromRGB(120, 98, 200), 1.2, 0.2)

local slotImg = Instance.new("ImageLabel")
slotImg.Size = UDim2.new(1, -4, 1, -4)
slotImg.Position = UDim2.new(0, 2, 0, 2)
slotImg.BackgroundTransparency = 1
slotImg.ScaleType = Enum.ScaleType.Fit
slotImg.Image = ""
slotImg.Parent = slotThumb
applyCorner(slotImg, 8)

local slotLabel = Instance.new("TextLabel")
slotLabel.Position = UDim2.new(0, 56, 0, 36)
slotLabel.Size = UDim2.new(0, 80, 0, 14)
slotLabel.BackgroundTransparency = 1
slotLabel.Text = "Ngay"
slotLabel.TextColor3 = Color3.fromRGB(180, 172, 212)
slotLabel.Font = Enum.Font.Gotham
slotLabel.TextSize = 9
slotLabel.TextXAlignment = Enum.TextXAlignment.Left
slotLabel.Parent = timelinePanel

local undoBtn = Instance.new("TextButton")
undoBtn.Position = UDim2.new(1, -298, 0, 52)
undoBtn.Size = UDim2.new(0, 92, 0, 28)
undoBtn.BackgroundColor3 = Color3.fromRGB(28, 24, 42)
undoBtn.Text = "↺ Hoàn tác"
undoBtn.TextColor3 = Color3.fromRGB(190, 182, 225)
undoBtn.Font = Enum.Font.Gotham
undoBtn.TextSize = 11
undoBtn.Parent = timelinePanel
applyCorner(undoBtn, 9)

local customizeBtn = Instance.new("TextButton")
customizeBtn.Position = UDim2.new(1, -200, 0, 52)
customizeBtn.Size = UDim2.new(0, 96, 0, 28)
customizeBtn.BackgroundColor3 = Color3.fromRGB(142, 118, 224)
customizeBtn.Text = "✎ Tùy chỉnh"
customizeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
customizeBtn.Font = Enum.Font.GothamBold
customizeBtn.TextSize = 11
customizeBtn.Parent = timelinePanel
applyCorner(customizeBtn, 9)

local restoreBtn = Instance.new("TextButton")
restoreBtn.Position = UDim2.new(1, -98, 0, 52)
restoreBtn.Size = UDim2.new(0, 86, 0, 28)
restoreBtn.BackgroundColor3 = Color3.fromRGB(28, 24, 42)
restoreBtn.Text = "↻ Khôi phục"
restoreBtn.TextColor3 = Color3.fromRGB(190, 182, 225)
restoreBtn.Font = Enum.Font.Gotham
restoreBtn.TextSize = 11
restoreBtn.Parent = timelinePanel
applyCorner(restoreBtn, 9)

-- Footer
local footerDot = Instance.new("Frame")
footerDot.Position = UDim2.new(0, 18, 1, -20)
footerDot.Size = UDim2.new(0, 8, 0, 8)
footerDot.BackgroundColor3 = Color3.fromRGB(152, 122, 255)
footerDot.Parent = mainFrame
applyCorner(footerDot, 4)

local footerLbl = Instance.new("TextLabel")
footerLbl.Position = UDim2.new(0, 32, 1, -26)
footerLbl.Size = UDim2.new(0, 320, 0, 18)
footerLbl.BackgroundTransparency = 1
footerLbl.Text = "Sẵn sàng khám phá avatar."
footerLbl.TextColor3 = Color3.fromRGB(155, 148, 185)
footerLbl.Font = Enum.Font.Gotham
footerLbl.TextSize = 11
footerLbl.TextXAlignment = Enum.TextXAlignment.Left
footerLbl.Parent = mainFrame

---------------------------------------------------------------------------
-- CAMERA 3D VIEWPORT
---------------------------------------------------------------------------
local function updateViewportCamera()
    local yawRad = math.rad(State.cameraYaw)
    local pitchRad = math.rad(State.cameraPitch)
    local target = Vector3.new(0, 2.2, 0)

    local offset = Vector3.new(
        math.sin(yawRad) * math.cos(pitchRad),
        math.sin(pitchRad),
        math.cos(yawRad) * math.cos(pitchRad)
    ) * State.cameraDistance

    vpCamera.CFrame = CFrame.new(target + offset, target)
end

local function renderPreviewModel(desc)
    worldModel:ClearAllChildren()
    State.currentModel = nil

    if not desc then
        vpPlaceholder.Visible = true
        return
    end

    local ok, model = pcall(function()
        return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
    end)

    if not ok or not model then
        vpPlaceholder.Visible = true
        return
    end

    vpPlaceholder.Visible = false
    model.Parent = worldModel

    local primary = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso") or model:FindFirstChild("UpperTorso")
    local pivot = CFrame.new(0, 0, 0)
    if primary then
        pivot = primary.CFrame
    end

    local ok2, cf, size = pcall(function()
        return model:GetBoundingBox()
    end)
    if ok2 and cf then
        local shift = Vector3.new(-cf.Position.X, -cf.Position.Y + size.Y * 0.5, -cf.Position.Z)
        model:PivotTo(model:GetPivot() + shift)
        State.cameraDistance = math.clamp(size.Y * 1.45, 5, 12)
    else
        State.cameraDistance = 6.5
    end

    State.currentModel = model
    State.cameraYaw = 25
    State.cameraPitch = 5
    updateViewportCamera()
end

minusBtn.MouseButton1Click:Connect(function()
    State.cameraDistance = math.clamp(State.cameraDistance - 0.8, 3, 16)
    updateViewportCamera()
end)

plusBtn.MouseButton1Click:Connect(function()
    State.cameraDistance = math.clamp(State.cameraDistance + 0.8, 3, 16)
    updateViewportCamera()
end)

-- Kéo xoay mô hình 3D
viewport.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        State.dragging = true
        State.lastInput = Vector2.new(input.Position.X, input.Position.Y)
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if not State.dragging then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        local current = Vector2.new(input.Position.X, input.Position.Y)
        local delta = current - State.lastInput
        State.lastInput = current
        State.cameraYaw = State.cameraYaw - delta.X * 0.6
        State.cameraPitch = math.clamp(State.cameraPitch + delta.Y * 0.4, -35, 45)
        updateViewportCamera()
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        State.dragging = false
    end
end)

---------------------------------------------------------------------------
-- PHÂN TÍCH MÓN ĐỒ
---------------------------------------------------------------------------
local function buildItemsSummary(desc)
    if not desc then return "Chưa chọn avatar." end

    local lines = {}
    local function addItem(label, value)
        if value and value ~= 0 and value ~= "" then
            table.insert(lines, string.format("• %s: %s", label, tostring(value)))
        end
    end

    addItem("Áo (Shirt)", desc.Shirt)
    addItem("Quần (Pants)", desc.Pants)
    addItem("Áo phông (T-Shirt)", desc.GraphicTShirt)

    local accessoryFields = {
        {"Mũ", desc.HatAccessory},
        {"Tóc", desc.HairAccessory},
        {"Mặt", desc.FaceAccessory},
        {"Sau lưng", desc.BackAccessory},
        {"Trước ngực", desc.FrontAccessory},
        {"Cổ", desc.NeckAccessory},
        {"Vai", desc.ShouldersAccessory},
        {"Eo", desc.WaistAccessory},
    }

    local accCount = 0
    for _, pair in ipairs(accessoryFields) do
        if pair[2] and pair[2] ~= "" then
            accCount += 1
            table.insert(lines, string.format("• %s: %s", pair[1], pair[2]))
        end
    end

    table.insert(lines, string.format("• Tổng phụ kiện: %d", accCount))
    table.insert(lines, string.format("• Tỷ lệ cơ thể: Cao %.2f / Rộng %.2f",
        desc.HeightScale or 1, desc.WidthScale or 1))

    return table.concat(lines, "\n")
end

---------------------------------------------------------------------------
-- DÒNG THỜI GIAN (UNDO / RESTORE)
---------------------------------------------------------------------------
local function addTimelineEntry(desc, labelText)
    if not desc then return end
    table.insert(State.timeline, {
        desc = cloneDescription(desc),
        label = labelText or "Mới",
    })
    State.timelineIndex = #State.timeline
    tlStatus.Text = "Đã lưu: " .. (labelText or "thay đổi")
    slotLabel.Text = "Ngay"
end

local function applyDescriptionToCharacter(desc, openBrookhavenEditor)
    local char = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
    local humanoid = char:FindFirstChildOfClass("Humanoid")
    if not humanoid then return false end

    local ok = pcall(function()
        humanoid:ApplyDescription(desc)
    end)

    -- Dự phòng nếu ApplyDescription bị chặn ở một số phụ kiện
    if not ok then
        for _, child in ipairs(char:GetChildren()) do
            if child:IsA("Accessory") then
                child:Destroy()
            end
        end

        if desc.Shirt and desc.Shirt ~= 0 then
            local shirt = char:FindFirstChildOfClass("Shirt") or Instance.new("Shirt", char)
            shirt.ShirtTemplate = "rbxassetid://" .. tostring(desc.Shirt)
        end
        if desc.Pants and desc.Pants ~= 0 then
            local pants = char:FindFirstChildOfClass("Pants") or Instance.new("Pants", char)
            pants.PantsTemplate = "rbxassetid://" .. tostring(desc.Pants)
        end
        if desc.GraphicTShirt and desc.GraphicTShirt ~= 0 then
            local tshirt = char:FindFirstChildOfClass("ShirtGraphic") or Instance.new("ShirtGraphic", char)
            tshirt.Graphic = "rbxassetid://" .. tostring(desc.GraphicTShirt)
        end

        local accFields = {
            desc.HatAccessory, desc.HairAccessory, desc.FaceAccessory,
            desc.BackAccessory, desc.FrontAccessory, desc.NeckAccessory,
            desc.ShouldersAccessory, desc.WaistAccessory
        }
        for _, str in ipairs(accFields) do
            for idStr in string.gmatch(str or "", "%d+") do
                pcall(function()
                    local asset = InsertService:LoadAsset(tonumber(idStr))
                    local acc = asset:FindFirstChildOfClass("Accessory")
                    if acc then
                        acc.Parent = char
                    end
                    asset:Destroy()
                end)
            end
        end
    end

    if openBrookhavenEditor then
        -- Tìm nút "Trình chỉnh sửa Avatar" của Brookhaven và kích hoạt
        local editorTriggered = false
        for _, d in ipairs(PlayerGui:GetDescendants()) do
            if d:IsA("TextButton") or d:IsA("ImageButton") then
                local txt = (d.Text or ""):lower()
                if txt:find("chỉnh sửa avatar") or txt:find("avatar editor") or txt:find("trình chỉnh sửa") then
                    editorTriggered = true
                    pcall(function()
                        if firesignal then
                            firesignal(d.MouseButton1Click)
                            firesignal(d.Activated)
                        else
                            d.MouseButton1Click:Fire()
                            d.Activated:Fire()
                        end
                    end)
                    break
                end
            elseif d:IsA("TextLabel") then
                local txt = (d.Text or ""):lower()
                if txt:find("trình chỉnh sửa avatar") then
                    local parentBtn = d.Parent
                    if parentBtn and (parentBtn:IsA("GuiButton") or parentBtn:FindFirstChildWhichIsA("GuiButton")) then
                        editorTriggered = true
                        local btn = parentBtn:IsA("GuiButton") and parentBtn or parentBtn:FindFirstChildWhichIsA("GuiButton")
                        pcall(function()
                            if firesignal then
                                firesignal(btn.MouseButton1Click)
                                firesignal(btn.Activated)
                            else
                                btn.MouseButton1Click:Fire()
                                btn.Activated:Fire()
                            end
                        end)
                        break
                    end
                end
            end
        end

        -- Đồng bộ dữ liệu vào bảng chỉnh sửa Brookhaven nếu nó có các ô nhập ID trang phục
        task.spawn(function()
            task.wait(0.35)
            for _, d in ipairs(PlayerGui:GetDescendants()) do
                if d:IsA("TextBox") and d.Visible then
                    local nameLower = (d.Name or ""):lower()
                    local phLower = (d.PlaceholderText or ""):lower()
                    if (nameLower:find("shirt") and not nameLower:find("tshirt")) or phLower:find("áo") then
                        if desc.Shirt and desc.Shirt ~= 0 then
                            d.Text = tostring(desc.Shirt)
                            d.FocusLost:Fire(false)
                        end
                    elseif nameLower:find("pants") or phLower:find("quần") then
                        if desc.Pants and desc.Pants ~= 0 then
                            d.Text = tostring(desc.Pants)
                            d.FocusLost:Fire(false)
                        end
                    elseif nameLower:find("tshirt") or phLower:find("phông") then
                        if desc.GraphicTShirt and desc.GraphicTShirt ~= 0 then
                            d.Text = tostring(desc.GraphicTShirt)
                            d.FocusLost:Fire(false)
                        end
                    end
                end
            end

            -- Bấm nút Áp dụng/Lưu/Xong trong khu chỉnh sửa Brookhaven (nếu vừa mở)
            if editorTriggered then
                for _, d in ipairs(PlayerGui:GetDescendants()) do
                    if (d:IsA("TextButton") or d:IsA("ImageButton")) and d.Visible then
                        local txt = (d.Text or ""):lower()
                        if txt == "áp dụng" or txt == "lưu" or txt == "xong" or txt:find("áp dụng avatar") then
                            -- Bỏ qua chính nút của bảng Sao chép Avatar
                            if d ~= applyBtn then
                                pcall(function()
                                    if firesignal then
                                        firesignal(d.MouseButton1Click)
                                    else
                                        d.MouseButton1Click:Fire()
                                    end
                                end)
                            end
                        end
                    end
                end
            end
        end)
    end

    return true
end

---------------------------------------------------------------------------
-- TẢI HỒ SƠ AVATAR
---------------------------------------------------------------------------
local function loadProfile(query)
    query = (query or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if query == "" then return end

    local userId, username, displayName

    local numericId = tonumber(query)
    if numericId then
        userId = numericId
        local okName, name = pcall(function()
            return Players:GetNameFromUserIdAsync(numericId)
        end)
        username = okName and name or ("User_" .. tostring(numericId))
        local okDisp, disp = pcall(function()
            return Players:GetUserInfoFromUserIdAsync(numericId) -- fallback bên dưới
        end)
        displayName = username
        if okDisp and disp and disp.DisplayName then
            displayName = disp.DisplayName
        end
    else
        local okId, id = pcall(function()
            return Players:GetUserIdFromNameAsync(query)
        end)
        if not okId or not id then
            profileName.Text = "Không tìm thấy người dùng"
            profileSub.Text = "Kiểm tra lại tên người dùng hoặc ID."
            return
        end
        userId = id
        username = query

        local okDisp, disp = pcall(function()
            local success, result = pcall(function()
                return Players:GetUserInfosByUserIdsAsync({id})
            end)
            if success and result and result[1] then
                return result[1].DisplayName
            end
            return query
        end)
        displayName = okDisp and disp or query
    end

    local okDesc, desc = pcall(function()
        return Players:GetHumanoidDescriptionFromUserId(userId)
    end)

    if not okDesc or not desc then
        profileName.Text = "Lỗi tải avatar"
        profileSub.Text = "Không thể tải HumanoidDescription."
        return
    end

    State.selectedUserId = userId
    State.selectedUsername = username
    State.selectedDisplayName = displayName
    State.currentDesc = cloneDescription(desc)

    profileName.Text = string.format("%s (@%s)", displayName, username)
    profileSub.Text = string.format("ID: %d • Đã tải hồ sơ\nXem trước không làm thay đổi nhân vật.", userId)
    avatarThumb.Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", userId)
    slotImg.Image = avatarThumb.Image
    itemsList.Text = buildItemsSummary(desc)

    renderPreviewModel(desc)
end

searchGoBtn.MouseButton1Click:Connect(function()
    loadProfile(searchBox.Text)
end)

searchBox.FocusLost:Connect(function(enterPressed)
    if enterPressed then
        loadProfile(searchBox.Text)
    end
end)

---------------------------------------------------------------------------
-- XỬ LÝ NÚT ÁP DỤNG / YÊU THÍCH / THÔNG TIN / HOÀN TÁC
---------------------------------------------------------------------------
applyBtn.MouseButton1Click:Connect(function()
    if not State.currentDesc then
        profileSub.Text = "Hãy tìm và chọn một avatar trước."
        return
    end

    local before = snapshotCharacter()
    if before then
        addTimelineEntry(before, "Trước khi đổi")
    end

    applyBtn.Text = "Đang tải qua Brookhaven..."
    task.spawn(function()
        local ok = applyDescriptionToCharacter(State.currentDesc, true)
        task.wait(0.45)
        addTimelineEntry(State.currentDesc, "Avatar: " .. tostring(State.selectedUsername))
        applyBtn.Text = ok and "✓ Đã áp dụng" or "✕ Lỗi áp dụng"
        task.wait(1.2)
        applyBtn.Text = "✓ Áp dụng avatar (Brookhaven)"
    end)
end)

favBtn.MouseButton1Click:Connect(function()
    if not State.selectedUserId then return end
    local key = tostring(State.selectedUserId)
    if State.favorites[key] then
        State.favorites[key] = nil
        favBtn.Text = "☆ Thêm yêu thích"
    else
        State.favorites[key] = {
            username = State.selectedUsername,
            display = State.selectedDisplayName,
        }
        favBtn.Text = "★ Đã yêu thích"
    end
end)

infoBtn.MouseButton1Click:Connect(function()
    if State.selectedUserId then
        profileSub.Text = string.format(
            "UserId: %d\nUsername: @%s • Display: %s",
            State.selectedUserId,
            State.selectedUsername or "?",
            State.selectedDisplayName or "?"
        )
    end
end)

undoBtn.MouseButton1Click:Connect(function()
    if #State.timeline == 0 then return end
    State.timelineIndex = math.max(1, State.timelineIndex - 1)
    local entry = State.timeline[State.timelineIndex]
    if entry and entry.desc then
        applyDescriptionToCharacter(entry.desc, false)
        renderPreviewModel(entry.desc)
        State.currentDesc = cloneDescription(entry.desc)
        tlStatus.Text = "Hoàn tác: " .. entry.label
    end
end)

restoreBtn.MouseButton1Click:Connect(function()
    local first = State.timeline[1]
    if first and first.desc then
        applyDescriptionToCharacter(first.desc, false)
        renderPreviewModel(first.desc)
        State.currentDesc = cloneDescription(first.desc)
        tlStatus.Text = "Đã khôi phục trạng thái đầu"
    end
end)

customizeBtn.MouseButton1Click:Connect(function()
    -- Mở nhanh khu chỉnh sửa Avatar của Brookhaven để tinh chỉnh thủ công
    for _, d in ipairs(PlayerGui:GetDescendants()) do
        if d:IsA("TextButton") or d:IsA("ImageButton") then
            local txt = (d.Text or ""):lower()
            if txt:find("chỉnh sửa avatar") or txt:find("trình chỉnh sửa") then
                pcall(function()
                    if firesignal then
                        firesignal(d.MouseButton1Click)
                        firesignal(d.Activated)
                    else
                        d.MouseButton1Click:Fire()
                        d.Activated:Fire()
                    end
                end)
                break
            end
        end
    end
    tlStatus.Text = "Đã mở khu chỉnh sửa Brookhaven"
end)

-- Lưu trạng thái ban đầu vào dòng thời gian
task.spawn(function()
    task.wait(1)
    local initial = snapshotCharacter()
    if initial then
        State.timeline = {{
            desc = initial,
            label = "Ban đầu",
        }}
        State.timelineIndex = 1
        slotImg.Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", LocalPlayer.UserId)
    end
end)

updateViewportCamera()