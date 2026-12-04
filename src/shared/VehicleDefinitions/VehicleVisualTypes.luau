--!strict
-- VehicleVisualTypes.luau
-- Type definitions for motorcycle and moped visual models and assembly.

export type AttachmentPoint = {
    name: string,
    cframe: CFrame,
    parentComponent: string,
}

export type ComponentSpec = {
    name: string,
    meshFileName: string,
    meshId: string?, -- Optional Roblox rbxassetid once uploaded
    offsetCFrame: CFrame,
    parentComponentName: string?,
    size: Vector3,
    material: Enum.Material,
    color: Color3,
    castShadow: boolean,
    canCollide: boolean,
}

export type VehicleVisualConfig = {
    vehicleId: string,
    displayName: string,
    era: string, -- e.g. "1986-1996"
    wheelbaseStuds: number,
    frontWheelRadiusStuds: number,
    rearWheelRadiusStuds: number,
    rakeAngleDeg: number,
    maxSteerAngleDeg: number,
    components: { [string]: ComponentSpec },
    attachmentPoints: { [string]: AttachmentPoint },
    lodDistances: {
        highDetailDistance: number,
        lowDetailDistance: number,
    },
}

export type VisualRigInstance = {
    model: Model,
    config: VehicleVisualConfig,
    components: { [string]: BasePart },
    attachments: { [string]: Attachment },
    steerPivot: BasePart?,
    frontWheel: BasePart?,
    rearWheel: BasePart?,
    swingarm: BasePart?,
}

return {}
