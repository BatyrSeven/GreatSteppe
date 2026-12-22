// Open the view onto actual moving formations, including when the camera
// orbits. The vector points toward the eye in world XZ per unit of height.
uniform vec4 companies[24];
uniform vec2 sight;
uniform int column_count = 0;

float company_cover(vec2 at, float reach) {
	float visibility = 0.;
	for (int i=0; i<column_count; i++) {
		vec4 company=companies[i];
		vec2 offset=at-company.xy;
		float ahead=clamp(dot(offset,sight)/max(.01,dot(sight,sight)),0.,reach);
		float separation=length(offset-ahead*sight);
		visibility=max(visibility,1.-smoothstep(company.z,company.w,separation));
	}
	return visibility;
}
