shader_type spatial;
render_mode unshaded;
uniform bool lamp = false;
varying vec3 local;
varying vec3 extent;
varying vec3 face;
varying float seed;

void vertex() {
	extent = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)) / 0.035;
	seed = fract(dot(MODEL_MATRIX[3].xz, vec2(0.127, 0.077)));
	face = NORMAL;
	VERTEX.y += lamp ? 4.0 : 0.5;
	local = VERTEX;
}

void fragment() {
	vec2 wall = vec2(abs(face.x) > .5 ? local.z * extent.z : local.x * extent.x, local.y * extent.y);
	vec3 trim = vec3(.83,.79,.60);
	vec3 facade = mix(vec3(.045,.15,.22),vec3(.09,.46,.49),seed);
	if (seed > .71) { facade = vec3(.88,.31,.16); }
	vec3 color = facade;
	if (face.y > .5) {
		vec2 roof = abs(local.xz);
		color = max(roof.x,roof.y) > .45 ? trim : facade * .65;
		if (max(roof.x,roof.y) < .19) { color = trim * .78; }
	} else {
		vec2 cell = fract(wall / vec2(3.0,4.0));
		float light = fract(sin(dot(floor(wall / vec2(3.,4.)), vec2(43.27,71.73)) + seed)*451.74);
		if (cell.x > .14 && cell.y > .28 && wall.y > 4.) {
			color = light > .83 ? vec3(1.,.75,.34) : vec3(.015,.056,.098) + facade * light * .18;
		}
		if (local.y > .977) { color = trim; }
		if (wall.y < 3.8) { color = vec3(.02,.07,.105); }
		color *= face.x > .5 ? .68 : 1.;
	}
	if (lamp) {
		color = local.y > 6.5 ? vec3(1.,.72,.23) : vec3(.025,.11,.16);
		if (local.y < .65) { color = vec3(.15,.55,.49); }
	}
	ALBEDO = color;
}
