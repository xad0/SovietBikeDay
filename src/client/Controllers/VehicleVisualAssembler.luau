--!strict
-- VehicleVisualAssembler.luau
-- Client-side / server-side visual assembly controller for motorcycles and mopeds.
-- Builds the visual rig, wires attachment points, and manages steering/wheel articulation.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VehicleVisualTypes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("VehicleDefinitions"):WaitForChild("VehicleVisualTypes"))

type VehicleVisualConfig = VehicleVisualTypes.VehicleVisualConfig
type VisualRigInstance = VehicleVisualTypes.VisualRigInstance
type ComponentSpec = VehicleVisualTypes.ComponentSpec

local VehicleVisualAssembler = {}

-- Assembles a visual rig inside a given parent Model
function VehicleVisualAssembler.assembleVisualRig(parentModel: Model, config: VehicleVisualConfig): VisualRigInstance
    local componentsFolder = Instance.new("Folder")
    componentsFolder.Name = "VisualComponents"
    componentsFolder.Parent = parentModel

    local createdParts: { [string]: BasePart } = {}
    local createdAttachments: { [string]: Attachment } = {}

    -- 1. Create component parts
    for compKey, spec in pairs(config.components) do
        local part: BasePart
        if spec.meshId and spec.meshId ~= "" then
            local meshPart = Instance.new("MeshPart")
            meshPart.MeshId = spec.meshId
            part = meshPart
        else
            -- Clean fallback part with exact dimensions and material
            local p = Instance.new("Part")
            p.Shape = (compKey == "FrontWheel" or compKey == "RearWheel") and Enum.PartType.Cylinder or Enum.PartType.Block
            part = p
        end

        part.Name = spec.name
        part.Size = spec.size
        part.Material = spec.material
        part.Color = spec.color
        part.CastShadow = spec.castShadow
        part.CanCollide = spec.canCollide
        part.CanTouch = false
        part.CanQuery = false
        part.CFrame = parentModel:GetPivot() * spec.offsetCFrame
        part.Parent = componentsFolder
        createdParts[compKey] = part
    end

    local rootPart = createdParts["Frame"] or parentModel.PrimaryPart
    if not rootPart then
        rootPart = next(createdParts) and createdParts[next(createdParts) :: string]
    end

    -- 2. Create Attachment points
    for attKey, attSpec in pairs(config.attachmentPoints) do
        local parentComp = createdParts[attSpec.parentComponent] or rootPart
        if parentComp then
            local att = Instance.new("Attachment")
            att.Name = attSpec.name
            att.CFrame = attSpec.cframe
            att.Parent = parentComp
            createdAttachments[attKey] = att
        end
    end

    -- 3. Create Motor6D joints for dynamic articulation
    local steerPivotPart = Instance.new("Part")
    steerPivotPart.Name = "SteerPivotPart"
    steerPivotPart.Size = Vector3.new(0.2, 0.2, 0.2)
    steerPivotPart.Transparency = 1
    steerPivotPart.CanCollide = false
    steerPivotPart.CanTouch = false
    steerPivotPart.CanQuery = false
    steerPivotPart.CFrame = parentModel:GetPivot() * (config.attachmentPoints["SteerPivot"] and config.attachmentPoints["SteerPivot"].cframe or CFrame.identity)
    steerPivotPart.Parent = componentsFolder
    createdParts["SteerPivot"] = steerPivotPart

    if rootPart then
        local steerMotor = Instance.new("Motor6D")
        steerMotor.Name = "SteerJoint"
        steerMotor.Part0 = rootPart
        steerMotor.Part1 = steerPivotPart
        steerMotor.C0 = config.attachmentPoints["SteerPivot"] and config.attachmentPoints["SteerPivot"].cframe or CFrame.identity
        steerMotor.C1 = CFrame.identity
        steerMotor.Parent = rootPart

        -- Attach FrontFork and Handlebars to SteerPivotPart
        local fork = createdParts["FrontFork"]
        if fork then
            local w = Instance.new("WeldConstraint")
            w.Part0 = steerPivotPart
            w.Part1 = fork
            w.Parent = steerPivotPart
        end
        local bars = createdParts["Handlebars"]
        if bars then
            local w = Instance.new("WeldConstraint")
            w.Part0 = steerPivotPart
            w.Part1 = bars
            w.Parent = steerPivotPart
        end

        -- Weld static frame components to Frame root
        for compKey, part in pairs(createdParts) do
            if compKey ~= "Frame" and compKey ~= "FrontFork" and compKey ~= "Handlebars" and compKey ~= "FrontWheel" and compKey ~= "SteerPivot" then
                local w = Instance.new("WeldConstraint")
                w.Part0 = rootPart
                w.Part1 = part
                w.Parent = rootPart
            end
        end
    end

    local rig: VisualRigInstance = {
        model = parentModel,
        config = config,
        components = createdParts,
        attachments = createdAttachments,
        steerPivot = steerPivotPart,
        frontWheel = createdParts["FrontWheel"],
        rearWheel = createdParts["RearWheel"],
        swingarm = createdParts["Swingarm"],
    }

    return rig
end

-- Articulates steering angle around the steering head axis
function VehicleVisualAssembler.setSteerAngle(rig: VisualRigInstance, angleDeg: number)
    local root = rig.components["Frame"]
    if not root then return end
    local steerJoint = root:FindFirstChild("SteerJoint") :: Motor6D?
    if steerJoint then
        local clampedAngle = math.clamp(angleDeg, -rig.config.maxSteerAngleDeg, rig.config.maxSteerAngleDeg)
        steerJoint.Transform = CFrame.Angles(0, math.rad(-clampedAngle), 0)
    end
end

-- Articulates wheel rotation for forward/reverse motion
function VehicleVisualAssembler.spinWheels(rig: VisualRigInstance, frontAngleRad: number, rearAngleRad: number)
    local fw = rig.frontWheel
    if fw then
        -- Relative pitch rotation for rolling
        local baseCF = rig.model:GetPivot() * (rig.config.components["FrontWheel"] and rig.config.components["FrontWheel"].offsetCFrame or CFrame.identity)
        fw.CFrame = baseCF * CFrame.Angles(frontAngleRad, 0, 0)
    end
    local rw = rig.rearWheel
    if rw then
        local baseCF = rig.model:GetPivot() * (rig.config.components["RearWheel"] and rig.config.components["RearWheel"].offsetCFrame or CFrame.identity)
        rw.CFrame = baseCF * CFrame.Angles(rearAngleRad, 0, 0)
    end
end

return table.freeze(VehicleVisualAssembler)
