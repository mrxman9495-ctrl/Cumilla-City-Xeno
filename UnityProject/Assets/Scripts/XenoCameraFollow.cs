using UnityEngine;

public class XenoCameraFollow : MonoBehaviour
{
    public Transform target;
    public Vector3 offset = new Vector3(0f, 4.2f, -6.5f);
    public float followSharpness = 9f;
    public float lookHeight = 1.35f;
    private float yaw;
    private float pitch = 12f;

    private void LateUpdate()
    {
        if (!target) return;
        if (Input.GetMouseButton(0))
        {
            yaw += Input.GetAxis("Mouse X") * 3f;
            pitch = Mathf.Clamp(pitch - Input.GetAxis("Mouse Y") * 2f, -5f, 55f);
        }
        if (Input.touchCount > 0 && Input.GetTouch(0).position.x >= Screen.width * 0.48f)
        {
            Vector2 d = Input.GetTouch(0).deltaPosition;
            yaw += d.x * 0.12f;
            pitch = Mathf.Clamp(pitch - d.y * 0.08f, -5f, 55f);
        }
        target.rotation = Quaternion.Euler(0f, yaw, 0f);
        Quaternion orbit = Quaternion.Euler(pitch, yaw, 0f);
        Vector3 desired = target.position + orbit * offset;
        transform.position = Vector3.Lerp(transform.position, desired, Time.deltaTime * followSharpness);
        transform.rotation = Quaternion.LookRotation(target.position + Vector3.up * lookHeight - transform.position);
    }
}
