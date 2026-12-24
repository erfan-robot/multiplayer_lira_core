import {
  type AbstractEngine, ArcRotateCamera, Color3, Color4, HemisphericLight,
  HavokPlugin, MeshBuilder, PhysicsAggregate, PhysicsCharacterController,
  PhysicsShapeType, Scene, StandardMaterial, Vector3, type Mesh,
} from "@babylonjs/core";
import { type BodyPort, type BodyState, type PlayerInput, type Vec3, validBody } from "./contracts.ts";

const GRAVITY = new Vector3(0, -9.81, 0);
const HEIGHT = 1.6;
const RADIUS = 0.35;
const SPAWN: Vec3 = [-3, 2, 0];
export const vector = (v: Vec3): Vector3 => new Vector3(...v);
const tuple = (v: Vector3): Vec3 => [v.x, v.y, v.z];

function material(scene: Scene, name: string, color: Color3, alpha = 1) {
  const m = new StandardMaterial(name, scene);
  m.diffuseColor = color;
  m.specularColor = new Color3(0.1, 0.1, 0.1);
  m.alpha = alpha;
  return m;
}

/** All contact queries and collision resolution are performed by Babylon/Havok.
 * The application supplies the same desired locomotion velocity on both peers. */
export class BabylonCharacter implements BodyPort {
  private controller: PhysicsCharacterController;
  constructor(private readonly scene: Scene) {
    this.controller = this.create(vector(SPAWN));
  }
  private create(position: Vector3): PhysicsCharacterController {
    return new PhysicsCharacterController(position, { capsuleHeight: HEIGHT, capsuleRadius: RADIUS }, this.scene);
  }
  capture(): BodyState {
    return { position: tuple(this.controller.getPosition()), velocity: tuple(this.controller.getVelocity()) };
  }
  restore(snapshot: BodyState): boolean {
    if (!validBody(snapshot)) return false;
    // Reset native controller contact caches when rolling back. This is safe
    // for the static arena; no dynamic body/world state is being reconstructed.
    const next = this.create(vector(snapshot.position));
    next.setVelocity(vector(snapshot.velocity));
    this.controller.dispose();
    this.controller = next;
    return true;
  }
  simulateTick(command: PlayerInput, dt: number, _replaying: boolean): boolean {
    if (!Number.isFinite(dt) || dt <= 0 ||
        !Number.isFinite(command.x) || !Number.isFinite(command.z) ||
        Math.hypot(command.x, command.z) > 1.00001) return false;
    const support = this.controller.checkSupport(dt, Vector3.Down());
    const speed = command.sprint ? 8 : 4;
    // Desired velocity is game-local input policy. The controller's integrate()
    // performs swept shape casts and collision response inside Havok, not here.
    const vertical = this.controller.getVelocity().y + GRAVITY.y * dt;
    this.controller.setVelocity(new Vector3(command.x * speed, vertical, command.z * speed));
    this.controller.integrate(dt, support, GRAVITY);
    if (!validBody(this.capture())) throw new Error("Havok returned nonfinite body state.");
    return true;
  }
  dispose(): void { this.controller.dispose(); }
}

export interface Arena {
  scene: Scene;
  character: BabylonCharacter;
  render: () => void;
  dispose: () => void;
}

/** Each world has its own independent Havok plugin, scene and static bodies. */
export function createArena(engine: AbstractEngine, havok: ConstructorParameters<typeof HavokPlugin>[1]): Arena {
  const scene = new Scene(engine);
  scene.clearColor = new Color4(0.065,0.10,0.14,1);
  const camera = new ArcRotateCamera("overview", -Math.PI/2, 0.87, 18, new Vector3(0,0,0),scene);
  camera.lowerRadiusLimit = 12;
  camera.upperRadiusLimit = 24;
  camera.setTarget(new Vector3(0,0,0));
  const light = new HemisphericLight("soft-sky", new Vector3(0.2,1,-0.4),scene);
  light.intensity = 0.9;
  if (!scene.enablePhysics(GRAVITY, new HavokPlugin(true,havok))) {
    scene.dispose();
    throw new Error("Havok physics initialization failed.");
  }
  const stone = material(scene,"obstacle",new Color3(0.23,0.31,0.39));
  const groundMaterial = material(scene,"ground",new Color3(0.12,0.19,0.23));

  function box(name: string, size: Vec3, position: Vec3, mat: StandardMaterial) {
    const mesh = MeshBuilder.CreateBox(name,{ width:size[0], height:size[1], depth:size[2] },scene);
    mesh.position.copyFrom(vector(position));
    mesh.material = mat;
    mesh.computeWorldMatrix(true);
    new PhysicsAggregate(mesh, PhysicsShapeType.BOX, { mass:0, friction:0.6, restitution:0 },scene);
  }
  box("floor",[16,0.5,12],[0,-0.25,0],groundMaterial);
  box("east-boundary",[0.4,2,12],[8,1,0],stone);
  box("west-boundary",[0.4,2,12],[-8,1,0],stone);
  box("north-boundary",[16,2,0.4],[0,1,6],stone);
  box("south-boundary",[16,2,0.4],[0,1,-6],stone);
  box("central-wall",[0.65,2.2,4.0],[2.5,1.1,0],stone);
  box("north-obstacle",[2.0,1.8,1.6],[-2,0.9,3.8],stone);
  box("south-obstacle",[1.5,1.6,1.8],[5,0.8,-3.5],stone);
  // Thin floor markings are display meshes only. No physics on ghosts or lines.
  const grid = material(scene,"grid",new Color3(0.19,0.27,0.30));
  for (let x=-7;x<=7;x+=1) {
    const line=MeshBuilder.CreateBox("grid-x",{width:0.015,height:0.006,depth:11.5},scene);
    line.position.set(x,0.004,0);line.material=grid;
  }
  for (let z=-5;z<=5;z+=1) {
    const line=MeshBuilder.CreateBox("grid-z",{width:15.5,height:0.006,depth:0.015},scene);
    line.position.set(0,0.004,z);line.material=grid;
  }
  const character = new BabylonCharacter(scene);
  scene.render(); // Initialize the native world; all other collider bodies are static.
  return {scene,character,render:()=>scene.render(),dispose:()=>{character.dispose();scene.dispose();}};
}

export function marker(scene: Scene, name: string, color: Color3, alpha = 1, scale=1): Mesh {
  const mesh = MeshBuilder.CreateCapsule(name,{height:HEIGHT,radius:RADIUS},scene);
  mesh.material = material(scene,name+"-material",color,alpha);
  mesh.scaling.setAll(scale);
  mesh.isPickable=false;
  return mesh;
}
export function moveMarker(mesh: Mesh, position?: Vec3): void {
  mesh.setEnabled(position !== undefined);
  if (position) mesh.position.copyFrom(vector(position));
}
