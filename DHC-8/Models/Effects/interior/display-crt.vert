#version 120
// CRT display fragment shader requires these varyings. The inherited ALS
// vertex shader does not provide them in FlightGear 2024.1.
varying vec3 VNormal;
varying vec3 vViewVec;
varying vec3 reflVec;
void main() {
    vec3 eyePosition = vec3(gl_ModelViewMatrix * gl_Vertex);
    VNormal = normalize(gl_NormalMatrix * gl_Normal);
    vViewVec = -eyePosition;
    reflVec = reflect(normalize(eyePosition), VNormal);
    gl_TexCoord[0] = gl_MultiTexCoord0;
    gl_Position = ftransform();
}
